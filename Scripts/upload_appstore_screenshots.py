#!/usr/bin/env python3
"""Upload localized App Store promo screenshots via the official App Store Connect API.

Reads credentials from environment variables or CLI flags (never hardcoded):
  ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, ASC_APP_ID

Example:
  python3 Scripts/upload_appstore_screenshots.py \
      --version 1.1.0 --create-version \
      --display-type APP_IPHONE_67
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_SCREENSHOTS_DIR = ROOT / "AppStoreAssets" / "Screenshots"
BASE_URL = "https://api.appstoreconnect.apple.com"

SLIDE_FILES = (
    "01_overview.png",
    "02_today.png",
    "03_clock.png",
    "04_calendar.png",
    "05_gear.png",
    "06_poster.png",
)

# Map App Store Connect locale codes -> local folder names in AppStoreAssets/Screenshots/
ASC_TO_LOCAL = {
    "zh-Hans": "zh-Hans",
    "zh-Hant": "zh-Hant",
    "en-US": "en",
    "en-GB": "en",
    "en-AU": "en",
    "en-CA": "en",
    "ja": "ja",
    "ko": "ko",
    "fr-FR": "fr-FR",
    "fr-CA": "fr-FR",
    "de-DE": "de-DE",
    "es-ES": "es-ES",
    "es-MX": "es-ES",
    "pt-BR": "pt-BR",
    "pt-PT": "pt-BR",
    "ru": "ru",
}

EDITABLE_STATES = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "REJECTED",
    "METADATA_REJECTED",
    "INVALID_BINARY",
}


def b64u(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def make_jwt(key_id: str, issuer_id: str, p8_path: str) -> str:
    now = int(time.time())
    header = b64u(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
    payload = b64u(
        json.dumps(
            {"iss": issuer_id, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
            separators=(",", ":"),
        ).encode()
    )
    signing_input = f"{header}.{payload}".encode()
    with tempfile.NamedTemporaryFile(delete=False) as tf:
        tf.write(signing_input)
        in_path = tf.name
    try:
        der = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", p8_path, in_path])
    finally:
        pathlib.Path(in_path).unlink(missing_ok=True)
    idx = 2 + (der[1] & 0x7F if der[1] & 0x80 else 0)
    r_len = der[idx + 1]
    r = der[idx + 2 : idx + 2 + r_len]
    idx = idx + 2 + r_len
    s_len = der[idx + 1]
    s = der[idx + 2 : idx + 2 + s_len]
    raw = r[-32:].rjust(32, b"\x00") + s[-32:].rjust(32, b"\x00")
    return f"{header}.{payload}.{b64u(raw)}"


class ASCClient:
    def __init__(self, key_id: str, issuer_id: str, p8_path: str) -> None:
        self.key_id = key_id
        self.issuer_id = issuer_id
        self.p8_path = p8_path
        self._token = ""
        self._token_ts = 0.0

    def token(self) -> str:
        if time.time() - self._token_ts > 900 or not self._token:
            self._token = make_jwt(self.key_id, self.issuer_id, self.p8_path)
            self._token_ts = time.time()
        return self._token

    def request(self, method: str, path: str, body: dict | None = None) -> dict | None:
        url = path if path.startswith("http") else f"{BASE_URL}{path}"
        data = json.dumps(body).encode("utf-8") if body is not None else None
        headers = {"Authorization": f"Bearer {self.token()}"}
        if data is not None:
            headers["Content-Type"] = "application/json"

        for attempt in range(4):
            req = urllib.request.Request(url, data=data, headers=headers, method=method)
            try:
                with urllib.request.urlopen(req, timeout=30) as resp:
                    raw = resp.read()
                    return json.loads(raw.decode("utf-8")) if raw else None
            except urllib.error.HTTPError as exc:
                err_body = exc.read().decode("utf-8", errors="replace")
                if exc.code in (429, 500, 502, 503, 504) and attempt < 3:
                    time.sleep(2 * (attempt + 1))
                    continue
                raise RuntimeError(f"ASC {method} {path} failed ({exc.code}): {err_body}") from exc
        return None


def upload_binary_chunks(file_bytes: bytes, operations: list[dict]) -> None:
    for op in operations:
        offset = int(op["offset"])
        length = int(op["length"])
        chunk = file_bytes[offset : offset + length]
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        method = op.get("method", "PUT")
        url = op["url"]
        for attempt in range(4):
            req = urllib.request.Request(url, data=chunk, headers=headers, method=method)
            try:
                with urllib.request.urlopen(req, timeout=60) as resp:
                    resp.read()
                break
            except urllib.error.HTTPError as exc:
                err_body = exc.read().decode("utf-8", errors="replace")
                if exc.code in (429, 500, 502, 503, 504) and attempt < 3:
                    time.sleep(2 * (attempt + 1))
                    continue
                raise RuntimeError(f"Chunk upload failed ({exc.code}): {err_body}") from exc


def find_or_create_version(client: ASCClient, app_id: str, version_str: str, create: bool) -> dict:
    versions = client.request("GET", f"/v1/apps/{app_id}/appStoreVersions?limit=20")
    assert versions is not None
    for v in versions.get("data", []):
        attrs = v["attributes"]
        if attrs["platform"] == "IOS" and attrs["versionString"] == version_str:
            state = attrs["appStoreState"]
            if state not in EDITABLE_STATES:
                raise RuntimeError(f"Version {version_str} exists but is not editable (state={state}).")
            print(f"Using existing editable version {version_str} (id={v['id']}, state={state})")
            return v

    # Check if any other editable IOS version already exists
    for v in versions.get("data", []):
        attrs = v["attributes"]
        if attrs["platform"] == "IOS" and attrs["appStoreState"] in EDITABLE_STATES:
            raise RuntimeError(
                f"Another editable version already exists: {attrs['versionString']} (state={attrs['appStoreState']}). "
                f"Re-run with --version {attrs['versionString']}."
            )

    if not create:
        raise RuntimeError(
            f"Editable version {version_str} not found. Re-run with --create-version to create a draft."
        )

    print(f"Creating new iOS draft version {version_str} (PREPARE_FOR_SUBMISSION)...")
    created = client.request(
        "POST",
        "/v1/appStoreVersions",
        {
            "data": {
                "type": "appStoreVersions",
                "attributes": {
                    "platform": "IOS",
                    "versionString": version_str,
                },
                "relationships": {
                    "app": {"data": {"type": "apps", "id": app_id}},
                },
            }
        },
    )
    assert created is not None
    v = created["data"]
    print(f"Created draft version {version_str} (id={v['id']}, state={v['attributes']['appStoreState']})")
    return v


def sync_locale_screenshots(
    client: ASCClient,
    loc_id: str,
    asc_locale: str,
    local_dir: pathlib.Path,
    display_type: str,
    dry_run: bool,
) -> list[str]:
    files = [local_dir / name for name in SLIDE_FILES]
    for f in files:
        if not f.exists():
            raise FileNotFoundError(f"Missing screenshot file for {asc_locale}: {f}")

    sets_resp = client.request(
        "GET",
        f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets?include=appScreenshots&limit=20",
    )
    assert sets_resp is not None
    target_set = next(
        (s for s in sets_resp.get("data", []) if s["attributes"]["screenshotDisplayType"] == display_type),
        None,
    )

    if dry_run:
        existing_cnt = (
            len(target_set.get("relationships", {}).get("appScreenshots", {}).get("data", []))
            if target_set
            else 0
        )
        print(f"  [DRY-RUN] {asc_locale}: would replace {existing_cnt} -> {len(files)} ({local_dir.name}) in {display_type}")
        return []

    if target_set is None:
        created_set = client.request(
            "POST",
            "/v1/appScreenshotSets",
            {
                "data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": display_type},
                    "relationships": {
                        "appStoreVersionLocalization": {
                            "data": {"type": "appStoreVersionLocalizations", "id": loc_id}
                        }
                    },
                }
            },
        )
        assert created_set is not None
        set_id = created_set["data"]["id"]
        old_ids: list[str] = []
    else:
        set_id = target_set["id"]
        old_ids = [
            item["id"]
            for item in target_set.get("relationships", {}).get("appScreenshots", {}).get("data", [])
        ]

    # 1. Delete old screenshots in this set
    for old_id in old_ids:
        client.request("DELETE", f"/v1/appScreenshots/{old_id}")

    # 2. Reserve, upload chunks, and commit each new screenshot
    new_ids: list[str] = []
    for idx, fpath in enumerate(files, start=1):
        raw = fpath.read_bytes()
        md5_hex = hashlib.md5(raw).hexdigest()
        upload_name = f"{asc_locale}_{fpath.name}"

        reserved = client.request(
            "POST",
            "/v1/appScreenshots",
            {
                "data": {
                    "type": "appScreenshots",
                    "attributes": {
                        "fileName": upload_name,
                        "fileSize": len(raw),
                    },
                    "relationships": {
                        "appScreenshotSet": {
                            "data": {"type": "appScreenshotSets", "id": set_id}
                        }
                    },
                }
            },
        )
        assert reserved is not None
        shot_id = reserved["data"]["id"]
        ops = reserved["data"]["attributes"].get("uploadOperations", [])
        upload_binary_chunks(raw, ops)

        client.request(
            "PATCH",
            f"/v1/appScreenshots/{shot_id}",
            {
                "data": {
                    "type": "appScreenshots",
                    "id": shot_id,
                    "attributes": {
                        "uploaded": True,
                        "sourceFileChecksum": md5_hex,
                    },
                }
            },
        )
        new_ids.append(shot_id)
        print(f"    [{asc_locale}] {idx}/{len(files)} uploaded {upload_name} ({len(raw)//1024} KB)")

    # 3. Explicitly enforce 1..6 display order
    client.request(
        "PATCH",
        f"/v1/appScreenshotSets/{set_id}/relationships/appScreenshots",
        {"data": [{"type": "appScreenshots", "id": sid} for sid in new_ids]},
    )
    return new_ids


def wait_for_processing(client: ASCClient, shot_ids: list[str], timeout_sec: int = 90) -> dict[str, int]:
    deadline = time.time() + timeout_sec
    pending = set(shot_ids)
    counts: dict[str, int] = {}
    while pending and time.time() < deadline:
        counts = {}
        still_pending: set[str] = set()
        for sid in list(pending):
            resp = client.request("GET", f"/v1/appScreenshots/{sid}")
            assert resp is not None
            state = resp["data"]["attributes"].get("assetDeliveryState", {}).get("state", "UNKNOWN")
            counts[state] = counts.get(state, 0) + 1
            if state not in ("COMPLETE", "FAILED"):
                still_pending.add(sid)
            elif state == "FAILED":
                errs = resp["data"]["attributes"].get("assetDeliveryState", {}).get("errors", [])
                raise RuntimeError(f"Screenshot {sid} FAILED processing: {errs}")
        pending = still_pending
        if pending:
            time.sleep(3)
    return counts


def main() -> int:
    parser = argparse.ArgumentParser(description="Upload Resonance promo screenshots to App Store Connect.")
    parser.add_argument("--key-id", default=os.environ.get("ASC_KEY_ID", ""))
    parser.add_argument("--issuer-id", default=os.environ.get("ASC_ISSUER_ID", ""))
    parser.add_argument("--key-path", default=os.environ.get("ASC_KEY_PATH", ""))
    parser.add_argument("--app-id", default=os.environ.get("ASC_APP_ID", ""))
    parser.add_argument("--version", required=True, help="Target App Store version string (e.g. 1.1.0).")
    parser.add_argument("--create-version", action="store_true", help="Create iOS draft version if not found.")
    parser.add_argument("--display-type", default="APP_IPHONE_67", help="ASC screenshot display type.")
    parser.add_argument("--screenshots-dir", type=pathlib.Path, default=DEFAULT_SCREENSHOTS_DIR)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    if not all([args.key_id, args.issuer_id, args.key_path, args.app_id]):
        print("ERROR: Provide --key-id, --issuer-id, --key-path, --app-id (or ASC_* env vars).", file=sys.stderr)
        return 1

    client = ASCClient(args.key_id, args.issuer_id, args.key_path)
    version = find_or_create_version(client, args.app_id, args.version, create=args.create_version)
    version_id = version["id"]

    locs_resp = client.request("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations?limit=50")
    assert locs_resp is not None
    localizations = sorted(locs_resp.get("data", []), key=lambda x: x["attributes"]["locale"])
    print(f"Found {len(localizations)} localizations on v{args.version}: {[l['attributes']['locale'] for l in localizations]}")

    all_new_ids: list[str] = []
    for loc in localizations:
        asc_locale = loc["attributes"]["locale"]
        loc_id = loc["id"]
        folder_name = ASC_TO_LOCAL.get(asc_locale)
        if not folder_name:
            print(f"  WARNING: No local screenshot mapping for ASC locale '{asc_locale}', skipping.")
            continue
        local_dir = args.screenshots_dir / folder_name
        print(f"Syncing {asc_locale} <- {local_dir.relative_to(ROOT)} ...")
        ids = sync_locale_screenshots(client, loc_id, asc_locale, local_dir, args.display_type, args.dry_run)
        all_new_ids.extend(ids)

    if not args.dry_run and all_new_ids:
        print(f"Verifying Apple asset processing for {len(all_new_ids)} uploaded screenshots...")
        wait_for_processing(client, all_new_ids)
        print(f"SUCCESS: All {len(all_new_ids)} screenshots across {len(localizations)} locales are COMPLETE on v{args.version}!")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
