#!/bin/bash
# Prints the UDID of the first available simulator of a device family, newest iOS runtime first.
# Usage: scripts/find-simulator.sh iPhone|iPad
set -euo pipefail
family="${1:?usage: scripts/find-simulator.sh iPhone|iPad}"
xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, re, sys
family = "SimDeviceType." + sys.argv[1]
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    match = re.search(r"\.iOS-(\d+)-(\d+)", runtime)
    return tuple(int(part) for part in match.groups()) if match else (0, 0)
for runtime in sorted((r for r in devices if ".iOS-" in r), key=version, reverse=True):
    for device in devices[runtime]:
        if family in device.get("deviceTypeIdentifier", ""):
            print(device["udid"])
            sys.exit(0)
sys.exit("no available " + sys.argv[1] + " simulator")
' "$family"
