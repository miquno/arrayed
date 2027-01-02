#!/bin/bash
# Project rules that the formatter cannot check. Run locally before pushing; CI runs it in the lint job.
# Each rule prints the offending lines and makes the script fail.
set -uo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo"
status=0

# Production Swift sources: the app and the packages, without tests.
production_sources() {
    git ls-files -- 'Arrayed/*.swift' 'Packages/*/Sources/*.swift'
}

# Reads lines from stdin into the array named by $1 (bash 3.2 has no mapfile).
read_into() {
    local name="$1" line
    eval "$name=()"
    while IFS= read -r line; do
        [ -n "$line" ] && eval "$name+=(\"\$line\")"
    done
}

fail_on() {
    local description="$1" pattern="$2"
    shift 2
    [ $# -eq 0 ] && return
    local hits
    hits=$(grep -nE "$pattern" "$@" 2>/dev/null || true)
    if [ -n "$hits" ]; then
        echo "error: $description"
        echo "$hits" | sed 's/^/  /'
        status=1
    fi
}

read_into sources < <(production_sources)
read_into app_sources < <(git ls-files -- 'Arrayed/*.swift')
read_into demo_sources < <(git ls-files -- 'Packages/ArrayedDemo/Sources/*.swift')
read_into non_transport < <(production_sources | grep -v '^Packages/UnraidAPI/Sources/UnraidAPI/URLSessionTransport.swift$')
read_into non_log < <(production_sources | grep -v '^Packages/UnraidAPI/Sources/UnraidAPI/ArrayedLog.swift$')
read_into non_keychain < <(production_sources | grep -v '^Packages/ArrayedSecurity/Sources/ArrayedSecurity/Keychain.swift$')
read_into plists < <(git ls-files -- '*.plist' '*.entitlements' 'project.yml')

fail_on "print-style output is not allowed in production code; use ArrayedLog" \
    '(^|[^A-Za-z0-9_.])(print|debugPrint|dump|NSLog|os_log)\(' ${sources[@]+"${sources[@]}"}
fail_on "Logger is created only in ArrayedLog" '(^|[^A-Za-z0-9_])Logger\(' ${non_log[@]+"${non_log[@]}"}
fail_on "try! and force casts are not allowed in production code" '(try!|as! )' ${sources[@]+"${sources[@]}"}
fail_on "URLSession is created only in URLSessionTransport" '(URLSession\(|URLSession\.shared)' ${non_transport[@]+"${non_transport[@]}"}
fail_on "the demo server must never use the network" '(URLSession|URLRequest|NWConnection|Network\.framework|import Network)' \
    ${demo_sources[@]+"${demo_sources[@]}"}
fail_on "no web views for server content" '(import WebKit|WKWebView)' ${sources[@]+"${sources[@]}"}
fail_on "no global ATS exceptions" '(NSAllowsArbitraryLoads|NSExceptionAllowsInsecureHTTPLoads)' ${plists[@]+"${plists[@]}"}
fail_on "credentials never go to UserDefaults" 'UserDefaults.*([Kk]ey|[Tt]oken|[Pp]assword|[Ss]ecret|[Cc]redential)' \
    ${sources[@]+"${sources[@]}"}

fail_on "the Keychain is used only in ArrayedSecurity/Keychain.swift" '(SecItem(Add|Update|Delete|CopyMatching)|kSecAttr)' \
    ${non_keychain[@]+"${non_keychain[@]}"}
fail_on "the device owner is checked only in ArrayedSecurity" 'import LocalAuthentication' \
    ${app_sources[@]+"${app_sources[@]}"} ${demo_sources[@]+"${demo_sources[@]}"}
fail_on "Keychain items are readable only while unlocked, only on this device, and never synced" \
    '(kSecAttrAccessible(Always|AfterFirstUnlock|WhenPasscode|WhenUnlocked([^T]|$))|kSecAttrSynchronizable.*(true|Any))' \
    ${sources[@]+"${sources[@]}"}

# Apple wants a reason in the privacy manifest for these APIs. The app uses none of them.
manifest="Arrayed/PrivacyInfo.xcprivacy"
require_reason() {
    local category="NSPrivacyAccessedAPICategory$1"
    grep -q "$category" "$manifest" && return
    fail_on "add $category with a reason to $manifest" "$2" ${sources[@]+"${sources[@]}"}
}
require_reason UserDefaults '(UserDefaults|@AppStorage)'
require_reason FileTimestamp '(creationDateKey|contentModificationDateKey|attributesOfItem|getattrlist|(^|[^A-Za-z_.])[fl]?stat\()'
require_reason SystemBootTime '(systemUptime|mach_absolute_time)'
require_reason DiskSpace '(volume(Available|Total)Capacity|systemFreeSize|systemSize|statv?fs)'
require_reason ActiveKeyboards 'activeInputModes'

# Mutations are confirmed only by the app's single confirmation flow.
confirmation_flow="Arrayed/DesignSystem/MutationConfirmation.swift"
hits=$([ ${#app_sources[@]} -gt 0 ] && grep -nE '(\.confirm\(\)|userDidConfirm)' "${app_sources[@]}" 2>/dev/null | grep -v "^$confirmation_flow:" || true)
if [ -n "$hits" ]; then
    echo "error: a mutation may only be confirmed in $confirmation_flow"
    echo "$hits" | sed 's/^/  /'
    status=1
fi

[ $status -eq 0 ] && echo "check-sources: OK"
exit $status
