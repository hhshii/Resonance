#!/usr/bin/env python3
"""Static localization, project hygiene, and privacy guardrail checks for Resonance."""

import json
import pathlib
import platform
import re
import subprocess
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

    # Forbid leaking internal Apple SDK framework name ("HealthKit") into end-user copy
    sdk_leaks: list[str] = []
    for key, entry in sorted(strings.items()):
        if not isinstance(entry, dict):
            continue
        for lang, loc in entry.get("localizations", {}).items():
            val = loc.get("stringUnit", {}).get("value", "")
            if "HealthKit" in val:
                sdk_leaks.append(f"{key}[{lang}]")
    if sdk_leaks:
        errors.append(f"User-facing copy must not leak internal 'HealthKit' SDK name (use Apple Health / Apple 健康): {sdk_leaks[:10]}")

    print(f"Localization check: {len(referenced)} referenced keys verified across {len(REQUIRED_LANGUAGES)} languages.")
    return errors


def check_project_hygiene() -> list[str]:
    errors: list[str] = []
    pbx = (ROOT / "Resonance.xcodeproj/project.pbxproj").read_text(encoding="utf-8")

    if "DEVELOPMENT_TEAM" in pbx:
        errors.append("Resonance.xcodeproj/project.pbxproj must not hardcode DEVELOPMENT_TEAM.")

    for forbidden_dep in ("XCRemoteSwiftPackageReference", "XCLocalSwiftPackageReference"):
        if forbidden_dep in pbx:
            errors.append(f"Unexpected Swift package dependency ({forbidden_dep}) detected in project.pbxproj.")
    for dep_file in ("Podfile", "Cartfile", "Package.swift"):
        if (ROOT / dep_file).exists():
            errors.append(f"Zero-dependency guardrail violated: unexpected {dep_file} at repo root.")

    if "IPHONEOS_DEPLOYMENT_TARGET = 18.0;" not in pbx:
        errors.append("project.pbxproj must keep IPHONEOS_DEPLOYMENT_TARGET = 18.0.")

    # Every Swift source file in App & Widget folders must be registered in project.pbxproj
    for folder in ("Resonance", "ResonanceWidgets"):
        for swift_file in sorted((ROOT / folder).rglob("*.swift")):
            if swift_file.name not in pbx:
                errors.append(f"Swift source {folder}/{swift_file.name} is not registered in Resonance.xcodeproj/project.pbxproj.")

    # Privacy, offline-only, and HealthKit read-only / unbounded-history guardrails
    store_text = (ROOT / "Resonance/ListeningStore.swift").read_text(encoding="utf-8")
    if ".headphoneAudioExposure" not in store_text:
        errors.append("ListeningStore.swift must query .headphoneAudioExposure.")
    if "requestAuthorization(toShare: nil, read:" not in store_text and "requestAuthorization(toShare: [], read:" not in store_text:
        errors.append("ListeningStore.swift must keep HealthKit authorization read-only (toShare: nil or []).")
    if "HKQuery.predicateForSamples(withStart: nil," not in store_text:
        errors.append("ListeningStore.swift must keep full-history HealthKit query unbounded (withStart: nil, no fixed 90-day floor).")

    forbidden_apis = (
        ("URLSession", "Network uploads/requests forbidden in offline app"),
        ("CloudKit", "CloudKit sync forbidden in local-only app"),
        ("CKContainer", "CloudKit sync forbidden in local-only app"),
        ("NSUbiquitousKeyValueStore", "iCloud KVS sync forbidden in local-only app"),
        ("ASAuthorization", "Account/sign-in APIs forbidden in local-only app"),
        ("WKWebView", "Embedded web views forbidden"),
        ("store.save(", "HealthKit write/save forbidden (read-only)"),
        ("store.delete(", "HealthKit delete forbidden (read-only)"),
        ("healthStore.save(", "HealthKit write/save forbidden (read-only)"),
        ("healthStore.delete(", "HealthKit delete forbidden (read-only)"),
    )
    for folder in ("Resonance", "ResonanceWidgets"):
        for swift_file in sorted((ROOT / folder).rglob("*.swift")):
            text = swift_file.read_text(encoding="utf-8")
            for token, reason in forbidden_apis:
                if token in text:
                    errors.append(f"{folder}/{swift_file.name} contains forbidden API '{token}': {reason}.")

    test_text = (ROOT / "Tests/ListeningReportTests.swift").read_text(encoding="utf-8")
    if "import HealthKit" in test_text or "HKHealthStore" in test_text:
        errors.append("Tests/ListeningReportTests.swift must remain pure synthetic (no HealthKit imports).")

    entitlements = (ROOT / "Resonance/Resonance.entitlements").read_text(encoding="utf-8")
    if "com.apple.developer.healthkit" not in entitlements:
        errors.append("Resonance.entitlements missing HealthKit entitlement.")

    print("Project hygiene, Xcode targets, offline privacy & HealthKit read-only guardrails verified.")
    return errors


def check_color_semantics() -> list[str]:
    """Enforce that Palette.volume (>=80 dB warning) never leaks into monotonic duration ramps."""
    errors: list[str] = []
    ramp_guards = [
        ("Resonance/ListeningCharts.swift", r"func heatmapColor\(.*?\n    \}", "AppThemeColor.heatmapColor"),
        ("Resonance/ListeningCharts.swift", r"private struct HourlyBarPlotCanvas:.*?\n\}", "HourlyBarPlotCanvas"),
        ("Resonance/TimingExplorer.swift", r"private struct WeekdayScheduleCanvas:.*?\n\}", "WeekdayScheduleCanvas"),
        ("Resonance/TrendExplorer.swift", r"private struct LuminousCalendarGrid:.*?\n\}", "LuminousCalendarGrid"),
    ]
    for rel, pattern, label in ramp_guards:
        text = (ROOT / rel).read_text(encoding="utf-8")
        m = re.search(pattern, text, re.S)
        if m and "Palette.volume" in m.group(0):
            errors.append(f"Color semantic violation: {label} ({rel}) must stay single-hue monotonic and never use Palette.volume.")

    # Forbid raw RGB Color(red:...) literals in core semantic UI modules (use Palette.* tokens instead)
    for rel in ("Resonance/ListeningSignature.swift", "Resonance/DeviceExplorer.swift", "Resonance/TrendExplorer.swift"):
        text = (ROOT / rel).read_text(encoding="utf-8")
        if "Color(red:" in text:
            errors.append(f"Raw RGB literal 'Color(red:...)' forbidden in {rel}; use semantic Palette.* tokens.")

    print("Color semantics guardrails verified.")
    return errors


def check_verify_script_parity() -> list[str]:
    """Ensure Scripts/verify.sh and .github/workflows/ci.yml compile the exact same unit test sources."""
    errors: list[str] = []
    verify_path = ROOT / "Scripts/verify.sh"
    ci_path = ROOT / ".github/workflows/ci.yml"
    if not verify_path.exists():
        return ["Missing canonical verification script Scripts/verify.sh."]
    if not ci_path.exists():
        return errors

    def extract_swift_sources(text: str) -> list[str]:
        m = re.search(r"swiftc\b.*?-o \.build/report-tests", text, re.S)
        if not m:
            return []
        return sorted(re.findall(r"(?:Resonance|Tests)/[A-Za-z0-9_]+\.swift", m.group(0)))

    v_srcs = extract_swift_sources(verify_path.read_text(encoding="utf-8"))
    c_srcs = extract_swift_sources(ci_path.read_text(encoding="utf-8"))
    if not v_srcs or v_srcs != c_srcs:
        errors.append(f"Unit test swiftc source drift between Scripts/verify.sh ({v_srcs}) and .github/workflows/ci.yml ({c_srcs}).")
    print(f"Verification script parity verified ({len(v_srcs)} Swift test sources).")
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
    "HardwareHuaweiFreeArc",
    "HardwareXiaomiOpenWear",
    "HardwareHonorOpen",
    "HardwareShokzOpenRun",
    "HardwareShokzOpenFit",
    "HardwareNankBone",
    "HardwareNankOpen",
    "HardwareCleerOpen",
    "HardwareOladanceOpen",
}

EAR_CLIP_ASSETS = {
    "HardwareGenericEarClip",
    "HardwareHuaweiFreeClip",
    "HardwareOppoEncoClip",
    "HardwareBoseOpen",
    "HardwareSanagClip",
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

    # 2b. On macOS, verify HEIC alpha transparency & pixel dimension bounds via sips
    if platform.system() == "Darwin" and app_assets and wid_assets:
        for label, assets, max_px in (("App", app_assets, 1200), ("Widget", wid_assets, 260)):
            cmd = ["sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", *[str(p) for p in sorted(assets.values())]]
            out = subprocess.check_output(cmd, text=True)
            cur_name = None
            w = h = None
            alpha = None

            def flush() -> None:
                if cur_name is None:
                    return
                if alpha != "yes":
                    errors.append(f"{label} asset {cur_name} must have an alpha channel (hasAlpha={alpha}).")
                if w is None or h is None or w != h or w > max_px:
                    errors.append(f"{label} asset {cur_name} must be square <= {max_px}px (got {w}x{h}).")

            for line in out.splitlines():
                stripped = line.strip()
                if stripped.endswith(".heic"):
                    flush()
                    cur_name = pathlib.Path(stripped).name
                    w = h = None
                    alpha = None
                elif stripped.startswith("pixelWidth:"):
                    w = int(stripped.split(":", 1)[1].strip())
                elif stripped.startswith("pixelHeight:"):
                    h = int(stripped.split(":", 1)[1].strip())
                elif stripped.startswith("hasAlpha:"):
                    alpha = stripped.split(":", 1)[1].strip()
            flush()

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

    # 4. Every HEIC asset must be classified by form factor
    classified_all = HALF_IN_EAR_ASSETS | IN_EAR_TIP_ASSETS | OPEN_EAR_ASSETS | EAR_CLIP_ASSETS | OVER_EAR_ASSETS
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
        elif vkind == "genericEarClip" and asset not in EAR_CLIP_ASSETS:
            errors.append(f"Form-factor mismatch: ear-clip spec {key} binds to non-ear-clip asset {asset}")

    # 5b. Verify every Spec brandKey is represented in worldBrandRegistry
    wb_match = re.search(r"static let worldBrandRegistry:.*?\n\s*\]", catalog_text, re.S)
    wb_brands = set(re.findall(r'brandKey:\s*"([^"]+)"', wb_match.group(0))) if wb_match else set()
    spec_brands = set(re.findall(r'brandKey:\s*"([^"]+)"', catalog_text))
    missing_brands = sorted(spec_brands - wb_brands)
    if missing_brands:
        errors.append(f"HeadphoneCatalog Spec brandKeys missing from worldBrandRegistry: {missing_brands}")

    print(
        f"Hardware assets check: {len(app_assets)} HEIC assets (App+Widget 100% parity, alpha & size verified), "
        f"{spec_count} catalog specs audited for uniqueness, brand registry & form-factor consistency."
    )
    return errors


def main() -> int:
    errors = (
        check_xcstrings()
        + check_project_hygiene()
        + check_color_semantics()
        + check_verify_script_parity()
        + check_hardware_assets()
    )
    if errors:
        for err in errors:
            print(f"::error::{err}", file=sys.stderr)
        return 1
    print("PASS: All CI static checks succeeded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
