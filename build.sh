#!/bin/bash
# Build the Browser Picker .app bundle and register it with Launch Services.
#
# Source lives in iCloud (this folder); the built .app goes to ~/Applications so the
# Mach-O binary is NOT subject to iCloud eviction/sync. Ad-hoc signed — fine for local
# testing; real signing/notarization comes at the M3 milestone.

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="$PROJECT_DIR/Sources/BrowserPicker"
PLIST="$PROJECT_DIR/Resources/Info.plist"

APP="$HOME/Applications/Browser Picker.app"
EXE_NAME="BrowserPicker"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"

echo "==> Stopping any running instance"
pkill -f "Browser Picker.app/Contents/MacOS/$EXE_NAME" 2>/dev/null || true

echo "==> Cleaning previous bundle"
# Drop the previous bundle's Launch Services registration (incl. the old spike id) so we
# don't leave a stale duplicate in the default-browser list.
[ -d "$APP" ] && "$LSREGISTER" -u "$APP" 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Compiling Swift sources"
# Collect sources into an array so paths containing spaces (iCloud!) survive intact.
SWIFT_FILES=()
while IFS= read -r -d '' f; do SWIFT_FILES+=("$f"); done \
	< <(find "$SRC_DIR" -name '*.swift' -print0)
# Pin the deployment target. The toolchain otherwise stamps minos=28.0, which Launch
# Services rejects on this OS (kLSIncompatibleSystemVersionErr / -10825).
swiftc -O \
	-target arm64-apple-macos13.0 \
	-o "$APP/Contents/MacOS/$EXE_NAME" \
	"${SWIFT_FILES[@]}" \
	-framework AppKit -framework SwiftUI -framework ServiceManagement

echo "==> Writing Info.plist"
cp "$PLIST" "$APP/Contents/Info.plist"
# PkgInfo helps older Launch Services paths.
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> Code signing (pass 1, so the binary can render the icon)"
codesign --force --sign - --identifier "com.victoradedini.BrowserPicker" "$APP"

# Generate the app icon once and cache it in Resources/ for reuse on later builds.
ICNS="$PROJECT_DIR/Resources/AppIcon.icns"
if [ ! -f "$ICNS" ]; then
	echo "==> Generating app icon (AppIcon.icns)"
	TMP="$(mktemp -d)"
	"$APP/Contents/MacOS/$EXE_NAME" --render appicon "$TMP/icon.png"
	ICONSET="$TMP/AppIcon.iconset"
	mkdir -p "$ICONSET"
	for s in 16 32 128 256 512; do
		sips -z "$s" "$s" "$TMP/icon.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
		d=$((s * 2))
		sips -z "$d" "$d" "$TMP/icon.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
	done
	iconutil -c icns "$ICONSET" -o "$ICNS"
fi
cp "$ICNS" "$APP/Contents/Resources/AppIcon.icns"

echo "==> Code signing (pass 2, with icon embedded)"
codesign --force --sign - --identifier "com.victoradedini.BrowserPicker" "$APP"

echo "==> Registering with Launch Services"
"$LSREGISTER" -f "$APP"

echo "==> Done: $APP"
codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true
