#!/bin/bash
# Render the app icon from the code and pack it as Resources/AppIcon.icns.
set -euo pipefail
cd "$(dirname "$0")"
swift build
TMP=$(mktemp -d)
.build/debug/PosturePal --icon "$TMP"
SET="$TMP/AppIcon.iconset"
mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/AppIcon-1024.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d "$TMP/AppIcon-1024.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
mkdir -p Resources
iconutil -c icns "$SET" -o Resources/AppIcon.icns
cp "$TMP/AppIcon-1024.png" docs/app-icon.png
cp "$TMP/menu-icon-large.png" docs/menu-icon.png
rm -rf "$TMP"
echo "Wrote Resources/AppIcon.icns"
