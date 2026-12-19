#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

mkdir -p .build/ModuleCache.noindex
swiftc -module-cache-path "$PWD/.build/ModuleCache.noindex" \
  Resonance/AnnualWrapped.swift \
  Resonance/HeadphoneCatalog.swift \
  Resonance/LaunchCache.swift \
  Resonance/ListeningBriefingCenter.swift \
  Resonance/ListeningMilestones.swift \
  Resonance/ListeningReport.swift \
  Resonance/Localization.swift \
  Resonance/WidgetSnapshot.swift \
  Tests/ListeningReportTests.swift \
  -o .build/report-tests
.build/report-tests

python3 -B -m unittest discover -s Tests -p 'test_*.py'
python3 Scripts/ci_checks.py

if [[ "${1:-}" == "--fast" ]]; then
  exit 0
fi

xcodebuild \
  -project Resonance.xcodeproj \
  -scheme Resonance \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$PWD/.build/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  SDK_STAT_CACHE_ENABLE=NO \
  COMPILER_INDEX_STORE_ENABLE=NO \
  ALWAYS_SEARCH_USER_PATHS=NO \
  build
