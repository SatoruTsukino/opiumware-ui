#!/usr/bin/env bash
set -euo pipefail

swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/OpiumwareUI"
APP_DIR="build/OpiumwareUI.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/OpiumwareUI"
if [ -d "$(dirname "$BIN_PATH")/OpiumwareUI_OpiumwareUI.bundle" ]; then
  cp -R "$(dirname "$BIN_PATH")/OpiumwareUI_OpiumwareUI.bundle" "$APP_DIR/Contents/Resources/"
fi
if [ -f "/Applications/Opiumware.app/Contents/Resources/OpiumwareIcon.icns" ]; then
  cp "/Applications/Opiumware.app/Contents/Resources/OpiumwareIcon.icns" "$APP_DIR/Contents/Resources/OpiumwareIcon.icns"
fi

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>OpiumwareUI</string>
  <key>CFBundleIconFile</key><string>OpiumwareIcon</string>
  <key>CFBundleIdentifier</key><string>com.satorutsukino.opiumware-ui</string>
  <key>CFBundleVersion</key><string>1.0.0</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleExecutable</key><string>OpiumwareUI</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "Built $APP_DIR"
