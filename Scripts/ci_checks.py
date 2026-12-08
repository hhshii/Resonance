#!/usr/bin/env python3
"""Static localization, project hygiene, and privacy guardrail checks for Resonance."""

import json
import pathlib
import platform
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REQUIRED_LANGUAGES = (
    "zh-Hans", "en", "zh-Hant", "ja", "ko", "es", "fr", "de", "pt-BR", "ru",
    "it", "nl", "sv", "da", "nb", "fi", "pl", "cs", "hu", "tr", "hi", "th", "vi", "ar",
)

# Asset form-factor sets enforced against HeadphoneCatalog.swift Spec entries
HALF_IN_EAR_ASSETS = set(
    "HardwareAirPods1 HardwareAirPods3 HardwareAirPods5 HardwareAirPodsClassic HardwareAirPodsOpen "
    "HardwareEarPods HardwareHuaweiFreeBudsOpen HardwareHuaweiFreeBuds4 HardwareXiaomiBuds "
    "HardwareRedmiBudsOpen HardwareOppoEncoOpen HardwareVivoTWSAir HardwareHonorOpenFit".split()
)
IN_EAR_TIP_ASSETS = set(
    "HardwareAirPodsPro HardwareAirPodsPro2 HardwareAirPodsPro3 HardwareBeatsInEar HardwareGenericInEar "
    "HardwareHuaweiFreeBudsPro HardwareHuaweiFreeBudsPro4 HardwareHuaweiFreeBudsI HardwareHuaweiFreeLace "
    "HardwareXiaomiBudsPro HardwareRedmiBuds HardwareOppoEnco HardwareOnePlusBuds HardwareVivoTWS "
    "HardwareIQOOTWS HardwareHonorEarbuds HardwareRealmeBuds HardwareMeizuBuds HardwareSonyWF "
    "HardwareBoseEarbuds HardwareSamsungBuds HardwareSennheiserMTW HardwareMarshallBuds HardwareJBLBuds "
    "HardwareNothingEar HardwareSoundcoreBuds HardwareEdifierBuds HardwareBWBuds HardwareBOBuds "
    "HardwareQCYBuds HardwareBaseusBuds HardwareMoondropBuds Hardware1MoreBuds HardwareFIILBuds "
    "HardwareRoseTechnicsBuds HardwareFiiOBuds HardwareUGREENBuds HardwareSoundPEATSBuds "
    "HardwareGooglePixelBuds HardwareBeatsPowerbeats HardwareSamsungBudsStem HardwareJabraBuds "
    "HardwareTechnicsBuds HardwareAudioTechnicaBuds".split()
)
OPEN_EAR_ASSETS = set(
    "HardwareGenericOpenEar HardwareHuaweiFreeArc HardwareXiaomiOpenWear HardwareHonorOpen "
    "HardwareShokzOpenRun HardwareShokzOpenFit HardwareNankBone HardwareNankOpen "
    "HardwareCleerOpen HardwareOladanceOpen HardwareNothingOpen HardwareSonyLinkBudsOpen".split()
)
EAR_CLIP_ASSETS = set(
    "HardwareGenericEarClip HardwareHuaweiFreeClip HardwareOppoEncoClip HardwareBoseOpen HardwareSanagClip".split()
)
OVER_EAR_ASSETS = set(
    "HardwareAirPodsMax HardwareHeadphonesStudio HardwareGenericOverEar HardwareHuaweiFreeBudsStudio "
    "HardwareRedmiOverEar HardwareSonyWH HardwareBoseQC HardwareSennheiserOverEar HardwareMarshallOverEar "
    "HardwareJBLOverEar HardwareSoundcoreOverEar HardwareEdifierOverEar HardwareBWOverEar HardwareBOOverEar "
    "HardwareQCYOverEar HardwareBaseusOverEar HardwareMoondropOverEar Hardware1MoreOverEar "
    "HardwareFiiOOverEar HardwareUGREENOverEar HardwareHiFiMANOverEar "
    "HardwareBeatsOverEar HardwareSonosAce HardwareAudioTechnicaOverEar HardwareBeyerdynamicOverEar "
    "HardwareShureOverEar HardwareFocalOverEar HardwareDysonOverEar HardwareSkullcandyOverEar".split()
)

FORM_FACTOR_BY_KIND = {
    "studioOverEar": ("over-ear", OVER_EAR_ASSETS),
    "airPodsOpen": ("half-in-ear", HALF_IN_EAR_ASSETS),
    "airPodsPro": ("in-ear", IN_EAR_TIP_ASSETS),
    "airPodsProCase": ("in-ear", IN_EAR_TIP_ASSETS),
    "genericInEar": ("in-ear", IN_EAR_TIP_ASSETS),
    "genericOpenEar": ("open-ear", OPEN_EAR_ASSETS),
    "genericEarClip": ("ear-clip", EAR_CLIP_ASSETS),
}


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _swift_files() -> list[tuple[str, pathlib.Path]]:
    return [(folder, p) for folder in ("Resonance", "ResonanceWidgets") for p in sorted((ROOT / folder).rglob("*.swift"))]


def check_xcstrings() -> list[str]:
    errors: list[str] = []
    for rel in ("Resonance/Localizable.xcstrings", "Resonance/InfoPlist.xcstrings", "Resonance/AppShortcuts.xcstrings"):
        p = ROOT / rel
        if not p.exists():
            errors.append(f"Missing string catalog: {rel}")
            continue
        try:
            json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"Invalid JSON in {rel}: {exc}")

    strings = json.loads(_read("Resonance/Localizable.xcstrings")).get("strings", {})
    pattern = re.compile(r'L10n\.(?:tr|fmt)\(\s*"([^"\\]+)"')
    referenced = {m.group(1) for _, f in _swift_files() for m in pattern.finditer(f.read_text(encoding="utf-8"))}

    missing_keys = sorted(k for k in referenced if k not in strings)
    if missing_keys:
        errors.append(f"Referenced localization keys missing in Localizable.xcstrings: {missing_keys}")

    def has_translation(entry: dict, lang: str) -> bool:
        loc = entry.get("localizations", {}).get(lang, {})
        if loc.get("stringUnit", {}).get("value"):
            return True
        plural = loc.get("variations", {}).get("plural", {})
        return any(v.get("stringUnit", {}).get("value") for v in plural.values())

    incomplete = [
        f"{key} missing {missing}"
        for key in sorted(referenced)
        if isinstance(entry := strings.get(key), dict)
        and (missing := [lang for lang in REQUIRED_LANGUAGES if not has_translation(entry, lang)])
    ]
    if incomplete:
        errors.append(f"Incomplete {len(REQUIRED_LANGUAGES)}-language translations ({len(incomplete)} keys): {incomplete[:10]}")

    sdk_leaks = [
        f"{key}[{lang}]"
        for key, entry in sorted(strings.items())
        if isinstance(entry, dict)
        for lang, loc in entry.get("localizations", {}).items()
        if "HealthKit" in loc.get("stringUnit", {}).get("value", "")
    ]
    if sdk_leaks:
        errors.append(f"User-facing copy must not leak internal 'HealthKit' SDK name (use Apple Health / Apple 健康): {sdk_leaks[:10]}")

    print(f"Localization check: {len(referenced)} referenced keys verified across {len(REQUIRED_LANGUAGES)} languages.")
    return errors


def check_project_hygiene() -> list[str]:
    errors: list[str] = []
    pbx = _read("Resonance.xcodeproj/project.pbxproj")

    if "DEVELOPMENT_TEAM" in pbx:
        errors.append("Resonance.xcodeproj/project.pbxproj must not hardcode DEVELOPMENT_TEAM.")
    for dep in ("XCRemoteSwiftPackageReference", "XCLocalSwiftPackageReference"):
        if dep in pbx:
            errors.append(f"Unexpected Swift package dependency ({dep}) detected in project.pbxproj.")
    for dep_file in ("Podfile", "Cartfile", "Package.swift"):
        if (ROOT / dep_file).exists():
            errors.append(f"Zero-dependency guardrail violated: unexpected {dep_file} at repo root.")
    if "IPHONEOS_DEPLOYMENT_TARGET = 18.0;" not in pbx:
        errors.append("project.pbxproj must keep IPHONEOS_DEPLOYMENT_TARGET = 18.0.")

    swift_files = _swift_files()
    for folder, swift_file in swift_files:
        if swift_file.name not in pbx:
            errors.append(f"Swift source {folder}/{swift_file.name} is not registered in Resonance.xcodeproj/project.pbxproj.")

    store_text = _read("Resonance/ListeningStore.swift")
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
    for folder, swift_file in swift_files:
        text = swift_file.read_text(encoding="utf-8")
        for token, reason in forbidden_apis:
            if token in text:
                errors.append(f"{folder}/{swift_file.name} contains forbidden API '{token}': {reason}.")

    test_text = _read("Tests/ListeningReportTests.swift")
    if "import HealthKit" in test_text or "HKHealthStore" in test_text:
        errors.append("Tests/ListeningReportTests.swift must remain pure synthetic (no HealthKit imports).")
    if "com.apple.developer.healthkit" not in _read("Resonance/Resonance.entitlements"):
        errors.append("Resonance.entitlements missing HealthKit entitlement.")

    print("Project hygiene, Xcode targets, offline privacy & HealthKit read-only guardrails verified.")
    return errors


def check_color_semantics() -> list[str]:
    """Enforce that Palette.volume (>=80 dB warning) never leaks into monotonic duration ramps."""
    errors: list[str] = []
    ramp_guards = (
        ("Resonance/ListeningCharts.swift", r"func heatmapColor\(.*?\n    \}", "AppThemeColor.heatmapColor"),
        ("Resonance/ListeningCharts.swift", r"private struct HourlyBarPlotCanvas:.*?\n\}", "HourlyBarPlotCanvas"),
        ("Resonance/TimingExplorer.swift", r"private struct WeekdayScheduleCanvas:.*?\n\}", "WeekdayScheduleCanvas"),
        ("Resonance/TrendExplorer.swift", r"private struct LuminousCalendarGrid:.*?\n\}", "LuminousCalendarGrid"),
    )
    for rel, pattern, label in ramp_guards:
        m = re.search(pattern, _read(rel), re.S)
        if m and "Palette.volume" in m.group(0):
            errors.append(f"Color semantic violation: {label} ({rel}) must stay single-hue monotonic and never use Palette.volume.")

    for rel in ("Resonance/ListeningSignature.swift", "Resonance/DeviceExplorer.swift", "Resonance/TrendExplorer.swift"):
        if "Color(red:" in _read(rel):
            errors.append(f"Raw RGB literal 'Color(red:...)' forbidden in {rel}; use semantic Palette.* tokens.")

    print("Color semantics guardrails verified.")
    return errors


def check_verify_script_parity() -> list[str]:
    """Ensure Scripts/verify.sh and .github/workflows/ci.yml compile the exact same unit test sources."""
    verify_path, ci_path = ROOT / "Scripts/verify.sh", ROOT / ".github/workflows/ci.yml"
    if not verify_path.exists():
        return ["Missing canonical verification script Scripts/verify.sh."]
    if not ci_path.exists():
        return []

    def extract(path: pathlib.Path) -> list[str]:
        m = re.search(r"swiftc\b.*?-o \.build/report-tests", path.read_text(encoding="utf-8"), re.S)
        return sorted(re.findall(r"(?:Resonance|Tests)/[A-Za-z0-9_]+\.swift", m.group(0))) if m else []

    v_srcs, c_srcs = extract(verify_path), extract(ci_path)
    errors = [] if (v_srcs and v_srcs == c_srcs) else [f"Unit test swiftc source drift between Scripts/verify.sh ({v_srcs}) and .github/workflows/ci.yml ({c_srcs})."]
    print(f"Verification script parity verified ({len(v_srcs)} Swift test sources).")
    return errors


def check_hardware_assets() -> list[str]:
    errors: list[str] = []
    app_dir, wid_dir = ROOT / "Resonance/HardwareAssets", ROOT / "ResonanceWidgets/WidgetHardwareAssets"

    for xc_rel in ("Resonance/Assets.xcassets", "ResonanceWidgets/WidgetAssets.xcassets"):
        xc_path = ROOT / xc_rel
        if xc_path.exists():
            stray = sorted(p.name for p in xc_path.iterdir() if p.name.startswith("Hardware"))
            if stray:
                errors.append(f"Legacy Hardware PNG imagesets forbidden in {xc_rel} (use transparent HEIC in HardwareAssets): {stray[:5]}")

    if not app_dir.is_dir() or not wid_dir.is_dir():
        return errors + ["Missing Resonance/HardwareAssets or ResonanceWidgets/WidgetHardwareAssets directory."]

    app_non_heic = [p.name for p in app_dir.iterdir() if not p.name.startswith(".") and not p.name.endswith(".heic")]
    wid_non_heic = [p.name for p in wid_dir.iterdir() if not p.name.startswith(".") and not p.name.endswith(".heic")]
    if app_non_heic or wid_non_heic:
        errors.append(f"Non-HEIC files found in HardwareAssets dirs: app={app_non_heic}, widget={wid_non_heic}")

    app_assets = {p.stem: p for p in app_dir.glob("Hardware*.heic")}
    wid_assets = {p.stem: p for p in wid_dir.glob("Hardware*.heic")}
    if set(app_assets) != set(wid_assets):
        errors.append(f"App vs Widget HEIC asset parity mismatch: only_app={sorted(set(app_assets) - set(wid_assets))}, only_widget={sorted(set(wid_assets) - set(app_assets))}")

    for label, assets, max_kb in (("App", app_assets, 220), ("Widget", wid_assets, 45)):
        for _, path in sorted(assets.items()):
            data = path.read_bytes()
            if len(data) < 512 or b"ftyp" not in data[:32] or not any(b in data[:32] for b in (b"heic", b"mif1", b"msf1")):
                errors.append(f"{label} asset {path.name} is not a valid HEIC file.")
            if (kb := len(data) / 1024.0) > max_kb:
                errors.append(f"{label} asset {path.name} exceeds {max_kb} KB budget ({kb:.1f} KB).")

    if platform.system() == "Darwin" and app_assets and wid_assets:
        for label, assets, max_px in (("App", app_assets, 1200), ("Widget", wid_assets, 260)):
            out = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", *[str(p) for p in sorted(assets.values())]], text=True)
            cur, w, h, alpha = None, None, None, None

            def flush() -> None:
                if cur is None:
                    return
                if alpha != "yes":
                    errors.append(f"{label} asset {cur} must have an alpha channel (hasAlpha={alpha}).")
                if w is None or h is None or w != h or w > max_px:
                    errors.append(f"{label} asset {cur} must be square <= {max_px}px (got {w}x{h}).")

            for line in map(str.strip, out.splitlines()):
                if line.endswith(".heic"):
                    flush()
                    cur, w, h, alpha = pathlib.Path(line).name, None, None, None
                elif line.startswith("pixelWidth:"):
                    w = int(line.split(":", 1)[1].strip())
                elif line.startswith("pixelHeight:"):
                    h = int(line.split(":", 1)[1].strip())
                elif line.startswith("hasAlpha:"):
                    alpha = line.split(":", 1)[1].strip()
            flush()

    catalog_text, charts_text, widget_snap_text = _read("Resonance/HeadphoneCatalog.swift"), _read("Resonance/ListeningCharts.swift"), _read("Resonance/WidgetSnapshot.swift")
    referenced = set(re.findall(r'"(Hardware[A-Za-z0-9]+)"', catalog_text + charts_text + widget_snap_text)) - {"HardwareAssets", "WidgetHardwareAssets"}
    if missing_files := sorted(referenced - set(app_assets)):
        errors.append(f"Swift references missing HEIC hardware assets: {missing_files}")

    ws_match = re.search(r"private var isWhiteShell: Bool \{(.*?)default:", charts_text, re.S)
    white_shell_registered = set(re.findall(r'"(Hardware[A-Za-z0-9]+)"', ws_match.group(1))) if ws_match else set()
    apple_defaults = {n for n in app_assets if n.startswith("HardwareAirPods") or n == "HardwareEarPods"}
    if unregistered_shell := sorted((set(app_assets) - apple_defaults) - white_shell_registered):
        errors.append(f"Hardware HEIC assets missing from HardwareProductView.isWhiteShell: {unregistered_shell}")

    classified_all = HALF_IN_EAR_ASSETS | IN_EAR_TIP_ASSETS | OPEN_EAR_ASSETS | EAR_CLIP_ASSETS | OVER_EAR_ASSETS
    if unclassified := sorted(set(app_assets) - classified_all):
        errors.append(f"New Hardware HEIC assets must be registered in ci_checks.py form-factor sets: {unclassified}")

    seen_keys: set[str] = set()
    spec_pattern = re.compile(r'Spec\(\s*canonicalKey:\s*"([^"]+)",\s*family:\s*\.(\w+),\s*brandKey:\s*"([^"]+)".*?visualKind:\s*\.(\w+)(?:,\s*assetName:\s*"([^"]+)")?', re.S)
    spec_count = 0
    for m in spec_pattern.finditer(catalog_text):
        spec_count += 1
        key, _, brand, vkind, asset = m.groups()
        if key in seen_keys:
            errors.append(f"Duplicate HeadphoneCatalog canonicalKey: {key}")
        seen_keys.add(key)
        if not asset:
            continue
        if brand != "apple" and (asset.startswith("HardwareAirPods") or asset == "HardwareEarPods"):
            errors.append(f"Non-Apple spec {key} ({brand}) illegally binds to Apple asset {asset}")
        if vkind in FORM_FACTOR_BY_KIND:
            ff_name, allowed = FORM_FACTOR_BY_KIND[vkind]
            if asset not in allowed:
                errors.append(f"Form-factor mismatch: {ff_name} spec {key} binds to non-{ff_name} asset {asset}")

    wb_match = re.search(r"static let worldBrandRegistry:.*?\n\s*\]", catalog_text, re.S)
    wb_brands = set(re.findall(r'brandKey:\s*"([^"]+)"', wb_match.group(0))) if wb_match else set()
    if missing_brands := sorted(set(re.findall(r'brandKey:\s*"([^"]+)"', catalog_text)) - wb_brands):
        errors.append(f"HeadphoneCatalog Spec brandKeys missing from worldBrandRegistry: {missing_brands}")

    print(f"Hardware assets check: {len(app_assets)} HEIC assets (App+Widget 100% parity, alpha & size verified), {spec_count} catalog specs audited for uniqueness, brand registry & form-factor consistency.")
    return errors


def check_app_icon_assets() -> list[str]:
    """Ensure every AppIcon*.appiconset contains valid PNGs (guards against ITMS-90033)."""
    errors: list[str] = []
    icon_sets = sorted((ROOT / "Resonance/Assets.xcassets").glob("AppIcon*.appiconset"))
    if not icon_sets:
        return ["No AppIcon*.appiconset found in Resonance/Assets.xcassets."]

    png_magic, total_pngs = b"\x89PNG\r\n\x1a\n", 0
    for icon_set in icon_sets:
        contents_path = icon_set / "Contents.json"
        if not contents_path.exists():
            errors.append(f"Missing Contents.json in {icon_set.relative_to(ROOT)}")
            continue
        referenced: set[str] = set()
        for entry in json.loads(contents_path.read_text(encoding="utf-8")).get("images", []):
            if not (fname := entry.get("filename")):
                continue
            referenced.add(fname)
            if not fname.lower().endswith(".png"):
                errors.append(f"App icon asset must be PNG (ITMS-90033): {icon_set.name}/{fname}")
            elif not (fpath := icon_set / fname).exists():
                errors.append(f"Missing referenced app icon file: {icon_set.name}/{fname}")
            elif fpath.read_bytes()[:8] != png_magic:
                errors.append(f"App icon file is not a valid PNG (ITMS-90033): {icon_set.name}/{fname}")

        for item in icon_set.iterdir():
            if item.name == "Contents.json" or item.name.startswith("."):
                continue
            if item.name not in referenced:
                errors.append(f"Unreferenced stray file in {icon_set.name}: {item.name}")
            else:
                total_pngs += 1

    settings_path = ROOT / "Resonance/SettingsSheet.swift"
    if settings_path.exists():
        enum_match = re.search(r"enum AppIconOption:\s*String.*?\{(.*?)\n\}", settings_path.read_text(encoding="utf-8"), re.S)
        if enum_match:
            declared = set(re.findall(r'case\s+\w+\s*=\s*"(AppIcon[^"]+)"', enum_match.group(1)))
            if missing := sorted(declared - {p.stem for p in icon_sets}):
                errors.append(f"AppIconOption references missing .appiconset(s): {missing}")

    print(f"App icon assets check: {len(icon_sets)} icon sets, {total_pngs} valid PNG files verified.")
    return errors


def main() -> int:
    errors = check_xcstrings() + check_project_hygiene() + check_color_semantics() + check_verify_script_parity() + check_hardware_assets() + check_app_icon_assets()
    if errors:
        for err in errors:
            print(f"::error::{err}", file=sys.stderr)
        return 1
    print("PASS: All CI static checks succeeded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
