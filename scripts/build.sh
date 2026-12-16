#!/bin/bash
# Build PlugBy.app (universal: Apple Silicon + Intel) into ./build
#   ./scripts/build.sh            → build only
#   ./scripts/build.sh --install  → build, copy to ~/Applications, launch
# Optional signing: export SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="PlugBy"
OUT="build"
APP="$OUT/$APP_NAME.app"
MIN_OS="13.0"

command -v swiftc >/dev/null 2>&1 || { echo "swiftc not found → run: xcode-select --install"; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "▶ Compiling (arm64 + x86_64)…"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -parse-as-library -target "$arch-apple-macos$MIN_OS" Sources/PlugBy/*.swift -o "$OUT/$APP_NAME-$arch"
done
lipo -create "$OUT/$APP_NAME-arm64" "$OUT/$APP_NAME-x86_64" -output "$APP/Contents/MacOS/$APP_NAME"
rm -f "$OUT/$APP_NAME-arm64" "$OUT/$APP_NAME-x86_64"

if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  echo "▶ Signing with: $SIGN_IDENTITY"
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"   # ad-hoc (required for arm64 to run)
fi

(cd "$OUT" && rm -f "$APP_NAME.zip" && ditto -c -k --keepParent "$APP_NAME.app" "$APP_NAME.zip")
echo "✓ Built $APP and $OUT/$APP_NAME.zip"

if [[ "${1:-}" == "--install" ]]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
  rm -rf "$DEST/$APP_NAME.app"
  cp -R "$APP" "$DEST/"
  open "$DEST/$APP_NAME.app"
  echo "✓ Installed to $DEST/$APP_NAME.app — hover the plug icon in your menu bar."
fi
