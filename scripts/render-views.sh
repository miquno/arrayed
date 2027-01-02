#!/bin/bash
# Renders the app's views and any design mocks in scratch/mocks/ to PNG files.
#
# Usage: scripts/render-views.sh [--device iphone|ipad|both] [--only Name,Name] [--sizes large,accessibility3]
#                                [--language en|de] [--mocks-only]
# Output: scratch/renders/<timestamp>-<language>/<iphone|ipad>/<View>-<light|dark>-<size>.png
# See scripts/README.md and docs/design-process.md.
set -euo pipefail

# Simulators: the first available iPhone and iPad (scripts/find-simulator.sh), or the UDIDs in
# ARRAYED_IPHONE_SIMULATOR / ARRAYED_IPAD_SIMULATOR.

repo="$(cd "$(dirname "$0")/.." && pwd)"
device="both"
only=""
sizes="large"
language="en"
mocks_only="0"

while [ $# -gt 0 ]; do
    case "$1" in
        --device) device="$2"; shift 2 ;;
        --only) only="$2"; shift 2 ;;
        --sizes) sizes="$2"; shift 2 ;;
        --language) language="$2"; shift 2 ;;
        --mocks-only) mocks_only="1"; shift ;;
        -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done

targets=()
case "$device" in
    iphone) targets=(iphone) ;;
    ipad) targets=(ipad) ;;
    both) targets=(iphone ipad) ;;
    *) echo "--device must be iphone, ipad, or both" >&2; exit 2 ;;
esac

# Register mocks: every type in scratch/mocks/ declared as `struct Name: RenderMock`.
mocks_dir="$repo/scratch/mocks"
catalog="$mocks_dir/_RenderMockCatalog.swift"
rm -f "$catalog"
if [ -d "$mocks_dir" ]; then
    names=$(grep -hoE 'struct[[:space:]]+[A-Za-z0-9_]+[[:space:]]*:[[:space:]]*RenderMock' "$mocks_dir"/*.swift 2>/dev/null \
        | sed -E 's/struct[[:space:]]+([A-Za-z0-9_]+).*/\1/' || true)
    if [ -n "$names" ]; then
        {
            echo "// Written by scripts/render-views.sh. Do not edit."
            echo "import SwiftUI"
            echo "final class ScratchMockCatalog: NSObject, RenderMockProviding {"
            echo "    @MainActor static var entries: [RenderEntry] {"
            echo "        ["
            for name in $names; do
                echo "            RenderEntry(name: $name.renderName) { AnyView($name()) },"
            done
            echo "        ]"
            echo "    }"
            echo "}"
        } > "$catalog"
    fi
fi

out="$repo/scratch/renders/$(date +%Y%m%d-%H%M%S)-$language"
derived="$repo/scratch/DerivedData-render"
mkdir -p "$out"

echo "Building…"
xcodebuild build-for-testing -project "$repo/Arrayed.xcodeproj" -scheme Arrayed \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$derived" -quiet \
    > "$out/build.log" 2>&1 || { echo "build failed, see $out/build.log" >&2; grep -E "error:" "$out/build.log" | sort -u | head -20 >&2; exit 1; }

status=0
for target in "${targets[@]}"; do
    if [ "$target" = "iphone" ]; then
        udid="${ARRAYED_IPHONE_SIMULATOR:-$("$repo/scripts/find-simulator.sh" iPhone || true)}"
    else
        udid="${ARRAYED_IPAD_SIMULATOR:-$("$repo/scripts/find-simulator.sh" iPad || true)}"
    fi
    if [ -z "$udid" ]; then
        echo "no $target simulator available; skipping" >&2
        status=1
        continue
    fi
    echo "Rendering on $target ($udid)…"
    TEST_RUNNER_ARRAYED_RENDER_DIR="$out" \
    TEST_RUNNER_ARRAYED_RENDER_SIZES="$sizes" \
    TEST_RUNNER_ARRAYED_RENDER_ONLY="$only" \
    TEST_RUNNER_ARRAYED_RENDER_MOCKS_ONLY="$mocks_only" \
    xcodebuild test-without-building -project "$repo/Arrayed.xcodeproj" -scheme Arrayed \
        -destination "id=$udid" -derivedDataPath "$derived" -testLanguage "$language" \
        -only-testing:ArrayedTests/ViewRenderTests > "$out/test-$target.log" 2>&1 \
        || { echo "rendering failed on $target, see $out/test-$target.log" >&2; status=1; }
done

find "$out" -name '*.png' | sort
echo "$out"
exit $status
