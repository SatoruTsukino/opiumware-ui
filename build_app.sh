#!/usr/bin/env bash
set -euo pipefail

swift build -c release --arch arm64 --arch x86_64
BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/OpiumwareUI"
APP_DIR="build/Copiumware.app"
INSTALL_DIR="/Applications/Copiumware.app"
rm -rf "$APP_DIR" build/OpiumwareUI.app
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Copiumware"
if [ -d "$(dirname "$BIN_PATH")/OpiumwareUI_OpiumwareUI.bundle" ]; then
  cp -R "$(dirname "$BIN_PATH")/OpiumwareUI_OpiumwareUI.bundle" "$APP_DIR/Contents/Resources/"
fi
if [ -f "Sources/OpiumwareUI/Resources/CopiumwareIcon.icns" ]; then
  cp "Sources/OpiumwareUI/Resources/CopiumwareIcon.icns" "$APP_DIR/Contents/Resources/CopiumwareIcon.icns"
elif [ -f "/Applications/Opiumware.app/Contents/Resources/OpiumwareIcon.icns" ]; then
  cp "/Applications/Opiumware.app/Contents/Resources/CopiumwareIcon.icns" "$APP_DIR/Contents/Resources/CopiumwareIcon.icns"
fi

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Copiumware</string>
  <key>CFBundleDisplayName</key><string>Copiumware</string>
  <key>CFBundleIconFile</key><string>CopiumwareIcon</string>
  <key>CFBundleIdentifier</key><string>com.satorutsukino.copiumware</string>
  <key>CFBundleVersion</key><string>1.0.0</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleExecutable</key><string>Copiumware</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

rm -rf "$INSTALL_DIR" /Applications/OpiumwareUI.app
cp -R "$APP_DIR" "$INSTALL_DIR"

echo "Built universal $APP_DIR and installed $INSTALL_DIR"
