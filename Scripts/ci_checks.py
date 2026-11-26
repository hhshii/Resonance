#!/usr/bin/env python3
"""Static localization, project hygiene, and privacy guardrail checks for Resonance."""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REQUIRED_LANGUAGES = ("zh-Hans", "en", "zh-Hant", "ja", "ko", "es", "fr", "de", "pt-BR", "ru")


def check_xcstrings() -> list[str]:
    errors: list[str] = []
    for rel in ("Resonance/Localizable.xcstrings", "Resonance/InfoPlist.xcstrings"):
        p = ROOT / rel
        if not p.exists():
            errors.append(f"Missing string catalog: {rel}")
            continue
        try:
            json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"Invalid JSON in {rel}: {exc}")

    loc_path = ROOT / "Resonance/Localizable.xcstrings"
    data = json.loads(loc_path.read_text(encoding="utf-8"))
    strings = data.get("strings", {})

    # Collect literal keys from L10n.tr("...") / L10n.fmt("...") across app & widgets
    referenced: set[str] = set()
    pattern = re.compile(r'L10n\.(?:tr|fmt)\(\s*"([^"\\]+)"')
    for folder in ("Resonance", "ResonanceWidgets"):
        for swift_file in (ROOT / folder).rglob("*.swift"):
            text = swift_file.read_text(encoding="utf-8")
            for match in pattern.finditer(text):
                referenced.add(match.group(1))

    missing_keys = sorted(k for k in referenced if k not in strings)
    if missing_keys:
        errors.append(f"Referenced localization keys missing in Localizable.xcstrings: {missing_keys}")

    incomplete: list[str] = []
    for key in sorted(referenced):
        entry = strings.get(key)
        if not isinstance(entry, dict):
            continue
        locs = entry.get("localizations", {})
        missing_langs = [
            lang
            for lang in REQUIRED_LANGUAGES
            if not locs.get(lang, {}).get("stringUnit", {}).get("value")
        ]
        if missing_langs:
            incomplete.append(f"{key} missing {missing_langs}")
    if incomplete:
        errors.append(f"Incomplete 10-language translations ({len(incomplete)} keys): {incomplete[:10]}")

    print(f"Localization check: {len(referenced)} referenced keys verified across {len(REQUIRED_LANGUAGES)} languages.")
    return errors


def check_project_hygiene() -> list[str]:
    errors: list[str] = []
    pbx = (ROOT / "Resonance.xcodeproj/project.pbxproj").read_text(encoding="utf-8")

    if "DEVELOPMENT_TEAM" in pbx:
        errors.append("Resonance.xcodeproj/project.pbxproj must not hardcode DEVELOPMENT_TEAM.")

    if "XCRemoteSwiftPackageReference" in pbx:
        errors.append("Unexpected remote Swift package dependency detected in project.pbxproj.")

    store_text = (ROOT / "Resonance/ListeningStore.swift").read_text(encoding="utf-8")
    if ".headphoneAudioExposure" not in store_text:
        errors.append("ListeningStore.swift must query .headphoneAudioExposure.")
    if "requestAuthorization(toShare: nil, read:" not in store_text and "requestAuthorization(toShare: [], read:" not in store_text:
        errors.append("ListeningStore.swift must keep HealthKit authorization read-only (toShare: nil or []).")

    entitlements = (ROOT / "Resonance/Resonance.entitlements").read_text(encoding="utf-8")
    if "com.apple.developer.healthkit" not in entitlements:
        errors.append("Resonance.entitlements missing HealthKit entitlement.")

    print("Project hygiene & HealthKit read-only guardrails verified.")
    return errors


def main() -> int:
    errors = check_xcstrings() + check_project_hygiene()
    if errors:
        for err in errors:
            print(f"::error::{err}", file=sys.stderr)
        return 1
    print("PASS: All CI static checks succeeded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
