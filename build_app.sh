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
  cp "/Applications/Opiumware.app/Contents/Resources/OpiumwareIcon.icns" "$APP_DIR/Contents/Resources/CopiumwareIcon.icns"
fi

# Universal headless shim (arm64 + x86_64) for wrapping installed /Applications/Opiumware.app invisibly
clang -shared -fobjc-arc -framework Cocoa -arch arm64 -arch x86_64 -x objective-c - -o "$APP_DIR/Contents/Resources/libNoGUI.dylib" <<'OBJC'
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>

@implementation NSApplication (NoGUI)
- (BOOL)nogui_setActivationPolicy:(NSApplicationActivationPolicy)policy {
    return [self nogui_setActivationPolicy:NSApplicationActivationPolicyProhibited];
}
- (void)nogui_activateIgnoringOtherApps:(BOOL)flag {}
- (void)nogui_activate {}
@end

@implementation NSWindow (NoGUI)
- (void)nogui_makeKeyAndOrderFront:(id)sender {}
- (void)nogui_orderFront:(id)sender {}
- (void)nogui_orderFrontRegardless {}
@end

__attribute__((constructor)) static void installNoGUI(void) {
    Method m1 = class_getInstanceMethod([NSApplication class], @selector(setActivationPolicy:));
    Method m2 = class_getInstanceMethod([NSApplication class], @selector(nogui_setActivationPolicy:));
    if (m1 && m2) method_exchangeImplementations(m1, m2);

    Method a1 = class_getInstanceMethod([NSApplication class], @selector(activateIgnoringOtherApps:));
    Method a2 = class_getInstanceMethod([NSApplication class], @selector(nogui_activateIgnoringOtherApps:));
    if (a1 && a2) method_exchangeImplementations(a1, a2);

    Method a3 = class_getInstanceMethod([NSApplication class], @selector(activate));
    Method a4 = class_getInstanceMethod([NSApplication class], @selector(nogui_activate));
    if (a3 && a4) method_exchangeImplementations(a3, a4);

    Method w1 = class_getInstanceMethod([NSWindow class], @selector(makeKeyAndOrderFront:));
    Method w2 = class_getInstanceMethod([NSWindow class], @selector(nogui_makeKeyAndOrderFront:));
    if (w1 && w2) method_exchangeImplementations(w1, w2);

    Method w3 = class_getInstanceMethod([NSWindow class], @selector(orderFront:));
    Method w4 = class_getInstanceMethod([NSWindow class], @selector(nogui_orderFront:));
    if (w3 && w4) method_exchangeImplementations(w3, w4);

    Method w5 = class_getInstanceMethod([NSWindow class], @selector(orderFrontRegardless));
    Method w6 = class_getInstanceMethod([NSWindow class], @selector(nogui_orderFrontRegardless));
    if (w5 && w6) method_exchangeImplementations(w5, w6);

    dispatch_async(dispatch_get_main_queue(), ^{
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    });
}
OBJC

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
