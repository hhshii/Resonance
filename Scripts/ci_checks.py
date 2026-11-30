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


# Asset form-factor sets enforced against HeadphoneCatalog.swift Spec entries
HALF_IN_EAR_ASSETS = {
    "HardwareAirPods1",
    "HardwareAirPods3",
    "HardwareAirPods5",
    "HardwareAirPodsClassic",
    "HardwareAirPodsOpen",
    "HardwareEarPods",
    "HardwareHuaweiFreeBudsOpen",
    "HardwareHuaweiFreeBuds4",
    "HardwareXiaomiBuds",
    "HardwareRedmiBudsOpen",
    "HardwareOppoEncoOpen",
    "HardwareVivoTWSAir",
    "HardwareHonorOpenFit",
}

IN_EAR_TIP_ASSETS = {
    "HardwareAirPodsPro",
    "HardwareAirPodsPro2",
    "HardwareAirPodsPro3",
    "HardwareBeatsInEar",
    "HardwareGenericInEar",
    "HardwareHuaweiFreeBudsPro",
    "HardwareHuaweiFreeBudsPro4",
    "HardwareHuaweiFreeBudsI",
    "HardwareHuaweiFreeLace",
    "HardwareXiaomiBudsPro",
    "HardwareRedmiBuds",
    "HardwareOppoEnco",
    "HardwareOnePlusBuds",
    "HardwareVivoTWS",
    "HardwareIQOOTWS",
    "HardwareHonorEarbuds",
    "HardwareRealmeBuds",
    "HardwareMeizuBuds",
    "HardwareSonyWF",
    "HardwareBoseEarbuds",
    "HardwareSamsungBuds",
    "HardwareSennheiserMTW",
    "HardwareMarshallBuds",
    "HardwareJBLBuds",
    "HardwareNothingEar",
    "HardwareSoundcoreBuds",
    "HardwareEdifierBuds",
    "HardwareBWBuds",
    "HardwareBOBuds",
    "HardwareQCYBuds",
    "HardwareBaseusBuds",
    "HardwareMoondropBuds",
    "Hardware1MoreBuds",
    "HardwareFIILBuds",
    "HardwareRoseTechnicsBuds",
    "HardwareFiiOBuds",
    "HardwareUGREENBuds",
    "HardwareSoundPEATSBuds",
}

OPEN_EAR_ASSETS = {
    "HardwareGenericOpenEar",
    "HardwareHuaweiFreeClip",
    "HardwareHuaweiFreeArc",
    "HardwareXiaomiOpenWear",
    "HardwareOppoEncoClip",
    "HardwareHonorOpen",
    "HardwareBoseOpen",
    "HardwareShokzOpenRun",
    "HardwareShokzOpenFit",
    "HardwareNankBone",
    "HardwareNankOpen",
    "HardwareSanagClip",
    "HardwareCleerOpen",
    "HardwareOladanceOpen",
}

OVER_EAR_ASSETS = {
    "HardwareAirPodsMax",
    "HardwareHeadphonesStudio",
    "HardwareGenericOverEar",
    "HardwareHuaweiFreeBudsStudio",
    "HardwareRedmiOverEar",
    "HardwareSonyWH",
    "HardwareBoseQC",
    "HardwareSennheiserOverEar",
    "HardwareMarshallOverEar",
    "HardwareJBLOverEar",
    "HardwareSoundcoreOverEar",
    "HardwareEdifierOverEar",
    "HardwareBWOverEar",
    "HardwareBOOverEar",
    "HardwareQCYOverEar",
    "HardwareBaseusOverEar",
    "HardwareMoondropOverEar",
    "Hardware1MoreOverEar",
    "HardwareFiiOOverEar",
    "HardwareUGREENOverEar",
    "HardwareHiFiMANOverEar",
}


def check_hardware_assets() -> list[str]:
    errors: list[str] = []
    app_dir = ROOT / "Resonance/HardwareAssets"
    wid_dir = ROOT / "ResonanceWidgets/WidgetHardwareAssets"

    # 1. Forbid legacy Hardware*.imageset PNGs in xcassets
    for xc_rel in ("Resonance/Assets.xcassets", "ResonanceWidgets/WidgetAssets.xcassets"):
        xc_path = ROOT / xc_rel
        if xc_path.exists():
            stray = sorted(p.name for p in xc_path.iterdir() if p.name.startswith("Hardware"))
            if stray:
                errors.append(f"Legacy Hardware PNG imagesets forbidden in {xc_rel} (use transparent HEIC in HardwareAssets): {stray[:5]}")

    if not app_dir.is_dir() or not wid_dir.is_dir():
        errors.append("Missing Resonance/HardwareAssets or ResonanceWidgets/WidgetHardwareAssets directory.")
        return errors

    # 2. Enforce HEIC-only, valid HEIC container header, size budgets, and 100% App<->Widget parity
    app_non_heic = [p.name for p in app_dir.iterdir() if not p.name.startswith(".") and not p.name.endswith(".heic")]
    wid_non_heic = [p.name for p in wid_dir.iterdir() if not p.name.startswith(".") and not p.name.endswith(".heic")]
    if app_non_heic or wid_non_heic:
        errors.append(f"Non-HEIC files found in HardwareAssets dirs: app={app_non_heic}, widget={wid_non_heic}")

    app_assets = {p.stem: p for p in app_dir.glob("Hardware*.heic")}
    wid_assets = {p.stem: p for p in wid_dir.glob("Hardware*.heic")}
    if set(app_assets) != set(wid_assets):
        only_app = sorted(set(app_assets) - set(wid_assets))
        only_wid = sorted(set(wid_assets) - set(app_assets))
        errors.append(f"App vs Widget HEIC asset parity mismatch: only_app={only_app}, only_widget={only_wid}")

    for label, assets, max_kb in (("App", app_assets, 220), ("Widget", wid_assets, 45)):
        for name, path in sorted(assets.items()):
            data = path.read_bytes()
            if len(data) < 512 or b"ftyp" not in data[:32] or not any(b in data[:32] for b in (b"heic", b"mif1", b"msf1")):
                errors.append(f"{label} asset {path.name} is not a valid HEIC file.")
            kb = len(data) / 1024.0
            if kb > max_kb:
                errors.append(f"{label} asset {path.name} exceeds {max_kb} KB budget ({kb:.1f} KB).")

    # 3. Every referenced "Hardware..." string in Swift must exist as HEIC and every non-Apple asset must be classified in isWhiteShell
    catalog_text = (ROOT / "Resonance/HeadphoneCatalog.swift").read_text(encoding="utf-8")
    charts_text = (ROOT / "Resonance/ListeningCharts.swift").read_text(encoding="utf-8")
    widget_snap_text = (ROOT / "Resonance/WidgetSnapshot.swift").read_text(encoding="utf-8")

    referenced = set(re.findall(r'"(Hardware[A-Za-z0-9]+)"', catalog_text + charts_text + widget_snap_text)) - {
        "HardwareAssets",
        "WidgetHardwareAssets",
    }
    missing_files = sorted(referenced - set(app_assets))
    if missing_files:
        errors.append(f"Swift references missing HEIC hardware assets: {missing_files}")

    ws_match = re.search(r"private var isWhiteShell: Bool \{(.*?)default:", charts_text, re.S)
    white_shell_registered = set(re.findall(r'"(Hardware[A-Za-z0-9]+)"', ws_match.group(1))) if ws_match else set()
    apple_defaults = {n for n in app_assets if n.startswith("HardwareAirPods") or n == "HardwareEarPods"}
    unregistered_shell = sorted((set(app_assets) - apple_defaults) - white_shell_registered)
    if unregistered_shell:
        errors.append(f"Hardware HEIC assets missing from HardwareProductView.isWhiteShell: {unregistered_shell}")

    # 4. Every HEIC asset must be classified in one of the 4 form-factor sets above
    classified_all = HALF_IN_EAR_ASSETS | IN_EAR_TIP_ASSETS | OPEN_EAR_ASSETS | OVER_EAR_ASSETS
    unclassified = sorted(set(app_assets) - classified_all)
    if unclassified:
        errors.append(f"New Hardware HEIC assets must be registered in ci_checks.py form-factor sets: {unclassified}")

    # 5. Audit every Spec in HeadphoneCatalog.swift for unique canonicalKey, no Apple cross-bleed, and form-factor consistency
    seen_keys: set[str] = set()
    spec_pattern = re.compile(
        r'Spec\(\s*canonicalKey:\s*"([^"]+)",\s*family:\s*\.(\w+),\s*brandKey:\s*"([^"]+)".*?'
        r'visualKind:\s*\.(\w+)(?:,\s*assetName:\s*"([^"]+)")?',
        re.S,
    )
    spec_count = 0
    for m in spec_pattern.finditer(catalog_text):
        spec_count += 1
        key, family, brand, vkind, asset = m.groups()
        if key in seen_keys:
            errors.append(f"Duplicate HeadphoneCatalog canonicalKey: {key}")
        seen_keys.add(key)
        if not asset:
            continue
        if brand != "apple" and (asset.startswith("HardwareAirPods") or asset == "HardwareEarPods"):
            errors.append(f"Non-Apple spec {key} ({brand}) illegally binds to Apple asset {asset}")
        if vkind == "studioOverEar" and asset not in OVER_EAR_ASSETS:
            errors.append(f"Form-factor mismatch: over-ear spec {key} binds to non-over-ear asset {asset}")
        elif vkind == "airPodsOpen" and asset not in HALF_IN_EAR_ASSETS:
            errors.append(f"Form-factor mismatch: half-in-ear spec {key} binds to non-half-in-ear asset {asset}")
        elif vkind in ("airPodsPro", "airPodsProCase", "genericInEar") and asset not in IN_EAR_TIP_ASSETS:
            errors.append(f"Form-factor mismatch: in-ear spec {key} binds to non-in-ear asset {asset}")
        elif vkind == "genericOpenEar" and asset not in OPEN_EAR_ASSETS:
            errors.append(f"Form-factor mismatch: open-ear spec {key} binds to non-open-ear asset {asset}")

    print(
        f"Hardware assets check: {len(app_assets)} HEIC assets (App+Widget 100% parity), "
        f"{spec_count} catalog specs audited for uniqueness & form-factor consistency."
    )
    return errors


def main() -> int:
    errors = check_xcstrings() + check_project_hygiene() + check_hardware_assets()
    if errors:
        for err in errors:
            print(f"::error::{err}", file=sys.stderr)
        return 1
    print("PASS: All CI static checks succeeded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
