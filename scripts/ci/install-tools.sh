#!/bin/bash
# Installs pinned developer tools on a CI runner from their GitHub releases, verified by SHA-256.
# Versions and checksums come from the workflow environment. Nothing is piped into a shell.
set -euo pipefail

tools="${RUNNER_TEMP:?RUNNER_TEMP is not set}/tools"
mkdir -p "$tools/bin" "$tools/downloads"

download() {
    local url="$1" sha256="$2" file="$3"
    curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --output "$file" "$url"
    echo "$sha256  $file" | shasum --algorithm 256 --check --strict
}

# XcodeGen
download "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip" \
    "$XCODEGEN_SHA256" "$tools/downloads/xcodegen.zip"
unzip -q -o "$tools/downloads/xcodegen.zip" -d "$tools/xcodegen"
xcodegen_bin="$(find "$tools/xcodegen" -type f -name xcodegen -perm -u+x | head -n 1)"
ln -sf "$xcodegen_bin" "$tools/bin/xcodegen"

# actionlint (lint job only)
if [ "${INSTALL_ACTIONLINT:-0}" = "1" ]; then
    [ "$(uname -m)" = "arm64" ] || { echo "actionlint checksum is pinned for arm64 only" >&2; exit 1; }
    download "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_darwin_arm64.tar.gz" \
        "$ACTIONLINT_SHA256" "$tools/downloads/actionlint.tar.gz"
    tar -xzf "$tools/downloads/actionlint.tar.gz" -C "$tools/bin" actionlint
fi

echo "$tools/bin" >> "${GITHUB_PATH:?GITHUB_PATH is not set}"
"$tools/bin/xcodegen" --version
