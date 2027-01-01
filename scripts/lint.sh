#!/bin/bash
# Runs every local lint check that CI runs in the lint job (except the XcodeGen drift check).
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo"
xcrun swift-format lint --strict --recursive --parallel \
    Arrayed ArrayedTests ArrayedUITests Packages/*/Package.swift Packages/*/Sources Packages/*/Tests
echo "swift-format: OK"
scripts/check-sources.sh
scripts/check-translations.py
