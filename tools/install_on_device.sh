#!/usr/bin/env bash
# Builds Unreel, signs it with the Personal Team and installs it on a connected iPhone.
# Usage: ./tools/install_on_device.sh [device-udid]
set -euo pipefail

cd "$(dirname "$0")/.."
BUNDLE_ID="com.maksymhrytsenko.unreel"

if [[ $# -ge 1 ]]; then
  DEVICE_ID="$1"
else
  # First paired, available iPhone.
  json="$(mktemp)"
  xcrun devicectl list devices --json-output "$json" >/dev/null
  DEVICE_ID="$(python3 -c '
import json, sys
devices = json.load(open(sys.argv[1]))["result"]["devices"]
for d in devices:
    hw, conn = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    if hw.get("deviceType") == "iPhone" and conn.get("pairingState") == "paired" and conn.get("tunnelState") != "unavailable":
        print(hw["udid"]); break
' "$json")"
  rm -f "$json"
fi

if [[ -z "${DEVICE_ID:-}" ]]; then
  echo "No paired iPhone found. Connect it by cable, unlock it and tap “Trust”." >&2
  exit 1
fi
echo "▶ Device: $DEVICE_ID"

xcodegen generate --quiet
xcodebuild -project Unreel.xcodeproj -scheme Unreel -configuration Debug \
  -destination "id=$DEVICE_ID" -derivedDataPath build/device \
  -allowProvisioningUpdates build | grep -E "error|BUILD (SUCCEEDED|FAILED)" || true

APP="build/device/Build/Products/Debug-iphoneos/Unreel.app"
[[ -d "$APP" ]] || { echo "Build failed" >&2; exit 1; }

xcrun devicectl device install app --device "$DEVICE_ID" "$APP"
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" || \
  echo "Installed. If launch failed: Settings → General → VPN & Device Management → trust the developer."
