#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

INSTALL=0
PACKAGE=0
case "${1:-}" in
  --install) INSTALL=1 ;;
  --package) PACKAGE=1 ;;
esac

swift build -c release --product ClipboardHistory

BIN="$(swift build -c release --show-bin-path)/ClipboardHistory"
APP="$ROOT/dist/ClipboardHistory.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/ClipboardHistory"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

chmod +x "$APP/Contents/MacOS/ClipboardHistory"
codesign --force --sign - --identifier app.clipboardhistory "$APP/Contents/MacOS/ClipboardHistory"
codesign --force --sign - --identifier app.clipboardhistory "$APP"

echo "Built $APP"

if [[ "$PACKAGE" -eq 1 ]]; then
  ZIP="$ROOT/dist/ClipboardHistory-macos.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "Packaged $ZIP"
fi

if [[ "$INSTALL" -eq 1 ]]; then
  DEST="/Applications/Clipboard History.app"
  rm -rf "$DEST"
  cp -R "$APP" "$DEST"
  echo "Installed $DEST"
fi
