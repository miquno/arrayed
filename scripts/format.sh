#!/bin/bash
# Formats all Swift sources in place with the swift-format that ships with Xcode.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo"
xcrun swift-format format --in-place --recursive --parallel \
    Arrayed ArrayedTests ArrayedUITests Packages/*/Package.swift Packages/*/Sources Packages/*/Tests
