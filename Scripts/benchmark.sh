#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/ModuleCache.noindex
swiftc -O -whole-module-optimization -module-cache-path "$PWD/.build/ModuleCache.noindex" \
  Resonance/{AnnualWrapped,HeadphoneCatalog,ListeningReport,Localization}.swift \
  Tests/ReportBenchmark.swift -o .build/report-benchmark
.build/report-benchmark
