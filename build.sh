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

echo "✍️  Signature locale…"
codesign --force --deep --sign - "$APP"

echo "✅ Terminé : $(pwd)/$APP"
echo "   Glissez-la dans le dossier Applications, puis double-cliquez dessus."
open -R "$APP"
