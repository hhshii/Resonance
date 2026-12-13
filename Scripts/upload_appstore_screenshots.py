#!/usr/bin/env python3
"""Upload localized App Store promo screenshots via the official App Store Connect API.

Reads credentials from environment variables or CLI flags (never hardcoded):
  ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, ASC_APP_ID

Example:
  python3 Scripts/upload_appstore_screenshots.py --version 1.1.0 --create-version --display-type APP_IPHONE_67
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
SLIDE_FILES = ("01_overview.png", "02_today.png", "03_clock.png", "04_calendar.png", "05_gear.png", "06_poster.png")

# Map App Store Connect locale codes -> local folder names in AppStoreAssets/Screenshots/
# Existing 10 locales use native localized screenshots; 14 newly added locales reuse English screenshots.
ASC_TO_LOCAL = {
    "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", "ja": "ja", "ko": "ko", "de-DE": "de-DE", "ru": "ru",
    "en-US": "en", "en-GB": "en", "en-AU": "en", "en-CA": "en",
    "fr-FR": "fr-FR", "fr-CA": "fr-FR", "es-ES": "es-ES", "es-MX": "es-ES", "pt-BR": "pt-BR", "pt-PT": "pt-BR",
    "it": "en", "nl-NL": "en", "sv": "en", "da": "en", "no": "en", "fi": "en",
    "pl": "en", "cs": "en", "hu": "en", "tr": "en", "hi": "en", "th": "en", "vi": "en", "ar-SA": "en",
}
EDITABLE_STATES = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}


def b64u(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def make_jwt(key_id: str, issuer_id: str, p8_path: str) -> str:
    now = int(time.time())
    header = b64u(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
    payload = b64u(json.dumps({"iss": issuer_id, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"}, separators=(",", ":")).encode())
    with tempfile.NamedTemporaryFile(delete=False) as tf:
        tf.write(f"{header}.{payload}".encode())
        in_path = tf.name
    try:
        der = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", p8_path, in_path])
    finally:
        pathlib.Path(in_path).unlink(missing_ok=True)
    idx = 2 + (der[1] & 0x7F if der[1] & 0x80 else 0)
    r_len = der[idx + 1]
    r = der[idx + 2 : idx + 2 + r_len]
    idx += 2 + r_len
    s = der[idx + 2 : idx + 2 + der[idx + 1]]
    raw_sig = r[-32:].rjust(32, b"\x00") + s[-32:].rjust(32, b"\x00")
    return f"{header}.{payload}.{b64u(raw_sig)}"


def _http_retry(url: str, method: str, data: bytes | None, headers: dict[str, str], timeout: int, err_label: str) -> bytes:
    for attempt in range(4):
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.read()
        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode("utf-8", errors="replace")
            # Retrying a reservation after an ambiguous server error can create an untracked duplicate.
            if (exc.code == 429 or (method != "POST" and exc.code in (500, 502, 503, 504))) and attempt < 3:
                time.sleep(2 * (attempt + 1))
                continue
            raise RuntimeError(f"{err_label} failed ({exc.code}): {err_body}") from exc
    return b""


def _res(rtype: str, attrs: dict, rels: dict[str, tuple[str, str]] | None = None, rid: str | None = None) -> dict:
    node: dict = {"type": rtype, "attributes": attrs}
    if rid is not None:
        node["id"] = rid
    if rels:
        node["relationships"] = {k: {"data": {"type": t, "id": i}} for k, (t, i) in rels.items()}
    return {"data": node}


class ASCClient:
    def __init__(self, key_id: str, issuer_id: str, p8_path: str) -> None:
        self.key_id, self.issuer_id, self.p8_path = key_id, issuer_id, p8_path
        self._token, self._token_ts = "", 0.0

    def token(self) -> str:
        if time.time() - self._token_ts > 900 or not self._token:
            self._token, self._token_ts = make_jwt(self.key_id, self.issuer_id, self.p8_path), time.time()
        return self._token

    def request(self, method: str, path: str, body: dict | None = None) -> dict | None:
        url = path if path.startswith("http") else f"{BASE_URL}{path}"
        data = json.dumps(body).encode("utf-8") if body is not None else None
        headers = {"Authorization": f"Bearer {self.token()}"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        raw = _http_retry(url, method, data, headers, timeout=30, err_label=f"ASC {method} {path}")
        return json.loads(raw.decode("utf-8")) if raw else None


def upload_binary_chunks(file_bytes: bytes, operations: list[dict]) -> None:
    for op in operations:
        offset, length = int(op["offset"]), int(op["length"])
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        _http_retry(op["url"], op.get("method", "PUT"), file_bytes[offset : offset + length], headers, timeout=60, err_label="Chunk upload")


def find_or_create_version(client: ASCClient, app_id: str, version_str: str, create: bool, dry_run: bool = False) -> dict | None:
    versions = client.request("GET", f"/v1/apps/{app_id}/appStoreVersions?limit=20")
    assert versions is not None
    ios_versions = [v for v in versions.get("data", []) if v["attributes"]["platform"] == "IOS"]

    for v in ios_versions:
        attrs = v["attributes"]
        if attrs["versionString"] == version_str:
            state = attrs["appStoreState"]
            if state not in EDITABLE_STATES:
                raise RuntimeError(f"Version {version_str} exists but is not editable (state={state}).")
            print(f"Using existing editable version {version_str} (id={v['id']}, state={state})")
            return v

    for v in ios_versions:
        attrs = v["attributes"]
        if attrs["appStoreState"] in EDITABLE_STATES:
            raise RuntimeError(f"Another editable version already exists: {attrs['versionString']} (state={attrs['appStoreState']}). Re-run with --version {attrs['versionString']}.")

    if not create:
        raise RuntimeError(f"Editable version {version_str} not found. Re-run with --create-version to create a draft.")

    if dry_run:
        print(f"[DRY-RUN] Would create iOS draft {version_str}. No draft localizations exist to inspect.")
        return None

    print(f"Creating new iOS draft version {version_str} (PREPARE_FOR_SUBMISSION)...")
    created = client.request("POST", "/v1/appStoreVersions", _res("appStoreVersions", {"platform": "IOS", "versionString": version_str}, {"app": ("apps", app_id)}))
    assert created is not None
    v = created["data"]
    print(f"Created draft version {version_str} (id={v['id']}, state={v['attributes']['appStoreState']})")
    return v


MAX_SCREENSHOTS = 10


def reserve_and_upload(client: ASCClient, set_id: str, name: str, raw: bytes, reserved_ids: list[str]) -> str:
    response = client.request("POST", "/v1/appScreenshots", _res(
        "appScreenshots", {"fileName": name, "fileSize": len(raw)}, {"appScreenshotSet": ("appScreenshotSets", set_id)}
    ))
    shot = response["data"]
    sid = shot["id"]
    reserved_ids.append(sid)
    upload_binary_chunks(raw, shot["attributes"]["uploadOperations"])
    client.request("PATCH", f"/v1/appScreenshots/{sid}", _res(
        "appScreenshots", {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}, rid=sid
    ))
    return sid


def verified_originals(local_dir: pathlib.Path, originals_dir: pathlib.Path | None,
                       obsolete: dict[str, dict], needed: int) -> dict[str, tuple[str, bytes]]:
    """Only vacate slots backed by the exact bytes Apple received."""
    if needed <= 0:
        return {}
    remaining = {sid: attrs for sid, attrs in obsolete.items() if attrs.get("sourceFileChecksum")}
    backups = {}

    def match(raw: bytes) -> None:
        checksum = hashlib.md5(raw).hexdigest()
        for sid, attrs in list(remaining.items()):
            if attrs["sourceFileChecksum"].lower() == checksum:
                backups[sid] = (attrs["fileName"], raw)
                del remaining[sid]
                if len(backups) == needed:
                    break

    if originals_dir:
        for path in originals_dir.iterdir():
            if path.is_file() and path.suffix.lower() in {".png", ".jpg", ".jpeg"}:
                match(path.read_bytes())
                if len(backups) == needed:
                    return backups
    # The generated originals are versioned in this repository.
    if local_dir.resolve().is_relative_to(ROOT) and (ROOT / ".git").exists():
        relative = local_dir.resolve().relative_to(ROOT)
        revisions = subprocess.check_output(
            ["git", "log", "--format=%H", "--", str(relative)], cwd=ROOT, text=True
        ).splitlines()
        for rev in revisions:
            for name in SLIDE_FILES:
                blob = subprocess.run(["git", "show", f"{rev}:{relative / name}"], cwd=ROOT, capture_output=True)
                if blob.returncode == 0:
                    match(blob.stdout)
                    if len(backups) == needed:
                        return backups
    raise RuntimeError(f"Not enough room to stage screenshots safely. Need {needed} verified originals, "
                       f"found {len(backups)}. Supply --originals-dir with the previous screenshot folders.")


def sync_locale_screenshots(client: ASCClient, loc_id: str, asc_locale: str, local_dir: pathlib.Path,
                            display_type: str, dry_run: bool, originals_dir: pathlib.Path | None = None) -> list[str]:
    files = [(f"{asc_locale}_{name}", (local_dir / name).read_bytes()) for name in SLIDE_FILES]
    if any(not raw for _, raw in files):
        raise ValueError(f"Empty screenshot in {local_dir}")
    sets = client.request("GET", f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets?limit=200")["data"]
    target = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == display_type), None)
    if target is None and dry_run:
        print(f"  [DRY-RUN] {asc_locale}: would create {display_type} and upload {len(files)} screenshots")
        return []
    if target is None:
        target = client.request("POST", "/v1/appScreenshotSets", _res(
            "appScreenshotSets", {"screenshotDisplayType": display_type},
            {"appStoreVersionLocalization": ("appStoreVersionLocalizations", loc_id)}
        ))["data"]
    set_id = target["id"]
    path = f"/v1/appScreenshotSets/{set_id}"

    def current() -> dict[str, dict]:
        response = client.request("GET", f"{path}/appScreenshots?limit=200")
        if response.get("links", {}).get("next"):
            raise RuntimeError(f"Partial screenshot listing for {set_id}")
        return {item["id"]: item["attributes"] for item in response["data"]}

    def reorder(ids: list[str]) -> None:
        client.request("PATCH", f"{path}/relationships/appScreenshots",
                       {"data": [{"type": "appScreenshots", "id": sid} for sid in ids]})

    old = current()
    obsolete = old.copy()
    desired = []
    for _, raw in files:
        checksum = hashlib.md5(raw).hexdigest()
        reuse = next((sid for sid, attrs in obsolete.items()
                      if (attrs.get("sourceFileChecksum") or "").lower() == checksum
                      and attrs.get("assetDeliveryState", {}).get("state") == "COMPLETE"), None)
        desired.append(reuse)
        if reuse:
            del obsolete[reuse]

    needed = max(0, len(old) + desired.count(None) - MAX_SCREENSHOTS)
    if dry_run:
        print(f"  [DRY-RUN] {asc_locale}: {desired.count(None)} uploads, {len(obsolete)} replacements, "
              f"{needed} verified originals required in {display_type}")
        return []
    backups = verified_originals(local_dir, originals_dir, obsolete, needed)
    staged = []
    try:
        for index, (name, raw) in enumerate(files):
            if desired[index] is not None:
                continue
            if len(old) + len(staged) == MAX_SCREENSHOTS and backups:
                wait_for_processing(client, staged)
                for sid in backups:
                    client.request("DELETE", f"/v1/appScreenshots/{sid}")
                    del obsolete[sid]
            desired[index] = reserve_and_upload(client, set_id, name, raw, staged)
        wait_for_processing(client, staged)
        ordered = desired + list(obsolete)
        live = current()
        if set(live) != set(ordered) or len(live) != len(ordered):
            raise RuntimeError(f"Screenshot set {set_id} changed during upload")
        if any(live[sid]["assetDeliveryState"]["state"] != "COMPLETE" for sid in desired):
            raise RuntimeError(f"Unconfirmed replacement in screenshot set {set_id}")
        if list(live) != ordered:
            reorder(ordered)
            if list(current()) != ordered:
                raise RuntimeError(f"Could not verify screenshot order in {set_id}")
    except (Exception, KeyboardInterrupt) as error:
        # A failed transfer must never strand an empty set or delete unrelated assets.
        try:
            live = current()
            for sid in staged:
                if sid in live:
                    client.request("DELETE", f"/v1/appScreenshots/{sid}")
            restored = {}
            restore_ids = []
            for sid, (name, raw) in backups.items():
                if sid not in live:
                    restored[sid] = reserve_and_upload(client, set_id, name, raw, restore_ids)
            wait_for_processing(client, restore_ids)
            original_order = [restored.get(sid, sid) for sid in old]
            remaining = list(current())
            if set(remaining) != set(original_order):
                raise RuntimeError("Screenshot membership changed during rollback")
            if remaining != original_order:
                reorder(original_order)
                if list(current()) != original_order:
                    raise RuntimeError("Original screenshot order could not be verified")
        except Exception as rollback_error:
            raise RuntimeError(f"{asc_locale} upload failed ({error}). Check {set_id}: rollback failed ({rollback_error})") from error
        raise

    # All replacements are processed and in order. If removal fails, keep the complete new set.
    for sid in obsolete:
        client.request("DELETE", f"/v1/appScreenshots/{sid}")
    final = current()
    if list(final) != desired or any(item["assetDeliveryState"]["state"] != "COMPLETE" for item in final.values()):
        raise RuntimeError(f"Could not verify final screenshot set {set_id} for {asc_locale}")
    return desired


def wait_for_processing(client: ASCClient, shot_ids: list[str], timeout_sec: int = 90) -> dict[str, int]:
    deadline, pending = time.monotonic() + timeout_sec, set(shot_ids)
    while pending and time.monotonic() < deadline:
        still_pending = set()
        for sid in list(pending):
            resp = client.request("GET", f"/v1/appScreenshots/{sid}")
            assert resp is not None
            delivery = resp["data"]["attributes"].get("assetDeliveryState", {})
            state = delivery.get("state", "UNKNOWN")
            if state == "FAILED":
                raise RuntimeError(f"Screenshot {sid} FAILED processing: {delivery.get('errors', [])}")
            if state != "COMPLETE":
                still_pending.add(sid)
        pending = still_pending
        if pending:
            time.sleep(3)
    if pending:
        raise TimeoutError(f"Screenshot processing timed out: {sorted(pending)}")
    return {"COMPLETE": len(shot_ids)}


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
    parser.add_argument("--originals-dir", type=pathlib.Path, help="Previous originals grouped by locale, for rollback at capacity.")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    if not all([args.key_id, args.issuer_id, args.key_path, args.app_id]):
        print("ERROR: Provide --key-id, --issuer-id, --key-path, --app-id (or ASC_* env vars).", file=sys.stderr)
        return 1

    client = ASCClient(args.key_id, args.issuer_id, args.key_path)
    version = find_or_create_version(client, args.app_id, args.version, create=args.create_version, dry_run=args.dry_run)
    if version is None:
        return 0
    locs_resp = client.request("GET", f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations?limit=50")
    assert locs_resp is not None
    localizations = sorted(locs_resp.get("data", []), key=lambda x: x["attributes"]["locale"])
    print(f"Found {len(localizations)} localizations on v{args.version}: {[l['attributes']['locale'] for l in localizations]}")

    verified = 0
    locales = 0
    for loc in localizations:
        asc_locale = loc["attributes"]["locale"]
        if not (folder_name := ASC_TO_LOCAL.get(asc_locale)):
            print(f"  WARNING: No local screenshot mapping for ASC locale '{asc_locale}', skipping.")
            continue
        local_dir = args.screenshots_dir / folder_name
        print(f"Syncing {asc_locale} <- {local_dir} ...")
        originals = args.originals_dir / folder_name if args.originals_dir else None
        verified += len(sync_locale_screenshots(client, loc["id"], asc_locale, local_dir, args.display_type, args.dry_run, originals))
        locales += 1

    if not args.dry_run and verified:
        print(f"SUCCESS: All {verified} screenshots across {locales} locales are COMPLETE on v{args.version}!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
