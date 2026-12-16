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
xcodegen_dir="$(dirname "$xcodegen_bin")"
# XcodeGen looks for its SettingPresets relative to the path it was started from. Started through a
# symlink in another directory, it silently drops all default build settings, so put its own bin
# directory on PATH and refuse to continue if the presets are not where it expects them.
if [ ! -d "$xcodegen_dir/SettingPresets" ] && [ ! -d "$xcodegen_dir/../share/xcodegen/SettingPresets" ]; then
    echo "XcodeGen SettingPresets not found next to $xcodegen_bin" >&2
    find "$tools/xcodegen" -maxdepth 4 >&2
    exit 1
fi
echo "$xcodegen_dir" >> "${GITHUB_PATH:?GITHUB_PATH is not set}"

# actionlint (lint job only)
if [ "${INSTALL_ACTIONLINT:-0}" = "1" ]; then
    [ "$(uname -m)" = "arm64" ] || { echo "actionlint checksum is pinned for arm64 only" >&2; exit 1; }
    download "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_darwin_arm64.tar.gz" \
        "$ACTIONLINT_SHA256" "$tools/downloads/actionlint.tar.gz"
    tar -xzf "$tools/downloads/actionlint.tar.gz" -C "$tools/bin" actionlint
fi

echo "$tools/bin" >> "$GITHUB_PATH"
"$xcodegen_bin" --version
