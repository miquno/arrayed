#!/bin/bash
# Selects an exact Xcode version on a CI runner and fails if it is not installed.
# Usage: scripts/ci/select-xcode.sh 27.3
set -euo pipefail
version="${1:?usage: select-xcode.sh <version>}"
path="/Applications/Xcode_${version}.app"
if [ ! -d "$path" ]; then
    echo "Xcode $version is not installed. Available:" >&2
    ls -d /Applications/Xcode*.app >&2 || true
    exit 1
fi
sudo xcode-select --switch "$path/Contents/Developer"
xcodebuild -version
