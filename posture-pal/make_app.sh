#!/bin/bash
# Build PosturePal.app and install it in ~/Applications. Run from anywhere.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
APP=build/PosturePal.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/PosturePal "$APP/Contents/MacOS/PosturePal"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R ../shared/Pal/Resources/Bear ../shared/Pal/Resources/Sheets "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Posture Pal</string>
  <key>CFBundleIdentifier</key><string>io.github.barrynauta.posturepal</string>
  <key>CFBundleExecutable</key><string>PosturePal</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
# Sign with a local certificate if there is one ("Barry Local Code Signing" in the login keychain, or set
# SIGN_IDENTITY): macOS ties privacy permissions (calendar) to the signature, and an ad hoc signature changes
# with every build, so the app would ask again after each rebuild. Without the certificate: ad hoc.
ID="${SIGN_IDENTITY:-Barry Local Code Signing}"
if security find-identity -p codesigning | grep -q "\"$ID\""; then
  codesign --force --sign "$ID" "$APP" >/dev/null
else
  codesign --force --sign - "$APP" >/dev/null 2>&1 || true
fi
mkdir -p ~/Applications
# stop a running copy before replacing it, and start the new one afterwards
was_running=0; pgrep -x PosturePal >/dev/null && was_running=1
pkill -x PosturePal 2>/dev/null || true
rm -rf ~/Applications/PosturePal.app
cp -R "$APP" ~/Applications/
touch ~/Applications/PosturePal.app
echo "Installed ~/Applications/PosturePal.app"
if [ $was_running = 1 ]; then open ~/Applications/PosturePal.app && echo "Restarted PosturePal"; fi
