#!/bin/bash
# Construit « Mac Nettoyeur.app » à partir du code source.
# Prérequis : les outils de développement Apple (commande : xcode-select --install)
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Mac Nettoyeur.app"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "❌ Les outils de développement Apple ne sont pas installés."
  echo "   Lancez : xcode-select --install   puis relancez ce script."
  exit 1
fi

echo "🔨 Compilation…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

xcrun swiftc -O -swift-version 5 -parse-as-library \
  -sdk "$(xcrun --show-sdk-path --sdk macosx)" \
  -target "$(uname -m)-apple-macos13.0" \
  Sources/*.swift \
  -o "$APP/Contents/MacOS/MacNettoyeur"

cp Info.plist "$APP/Contents/Info.plist"

echo "🎨 Icône…"
ICONSET="build/AppIcon.iconset"
mkdir -p "$ICONSET"
for SZ in 16 32 128 256 512; do
  sips -z $SZ $SZ Icon/icon-1024.png --out "$ICONSET/icon_${SZ}x${SZ}.png" >/dev/null
  sips -z $((SZ*2)) $((SZ*2)) Icon/icon-1024.png --out "$ICONSET/icon_${SZ}x${SZ}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"


echo "✍️  Signature locale…"
codesign --force --deep --sign - "$APP"

echo "✅ Terminé : $(pwd)/$APP"
echo "   Glissez-la dans le dossier Applications, puis double-cliquez dessus."
open -R "$APP"
