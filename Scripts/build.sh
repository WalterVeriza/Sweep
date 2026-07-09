#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Sweep"
VERSION="2.1.0"
BUILD_DIR="$ROOT/.build"
DIST="$ROOT/dist"
APP_DIR="$DIST/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "→ Building $APP_NAME $VERSION (release)…"
cd "$ROOT"
swift build -c release --product Sweep

BIN="$BUILD_DIR/release/Sweep"
if [[ ! -x "$BIN" ]]; then
  echo "Binary not found at $BIN"
  exit 1
fi

echo "→ Packaging app bundle…"
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES"
cp "$BIN" "$MACOS_DIR/$APP_NAME"

# Minimal template icon via SF Symbol isn't embeddable easily; skip icns if none
if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/Resources/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>fr</string>
	<key>CFBundleExecutable</key>
	<string>Sweep</string>
	<key>CFBundleIdentifier</key>
	<string>com.walterveriza.sweep</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Sweep</string>
	<key>CFBundleDisplayName</key>
	<string>Sweep</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>21</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSUserNotificationAlertStyle</key>
	<string>alert</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>NSHumanReadableCopyright</key>
	<string>© 2026 Walter Veriza. Created by Walter Veriza (walterveriza).</string>
	<key>SweepAuthor</key>
	<string>Walter Veriza</string>
	<key>SweepOrigin</key>
	<string>SWEEP_ORIGIN::author=Walter_Veriza::slug=walterveriza::year=2026</string>
</dict>
</plist>
PLIST

# PkgInfo
echo -n "APPL????" > "$CONTENTS/PkgInfo"

codesign --force --deep --sign - "$APP_DIR" 2>/dev/null || true

echo "✓ App ready: $APP_DIR"
echo "  open \"$APP_DIR\""
