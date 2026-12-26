#!/bin/bash
# Compila Navaja, arma el .app y lo firma.
#   ./build.sh           → build/Navaja.app
#   ./build.sh install   → además lo copia a /Applications y lo abre
#
# macOS recuerda los permisos (Accesibilidad, Grabación de pantalla) por la
# firma. Con un certificado siguen valiendo al recompilar; sin él se firma
# ad hoc y hay que volver a darlos en cada compilación.
#   NAVAJA_SIGN_IDENTITY="Apple Development: …" ./build.sh   → usa ese certificado
set -euo pipefail
cd "$(dirname "$0")"

AUTHOR_IDENTITY="2AEA8F61F6A3AF98AEC17487005ED9AB8325A9F8"
INSTALLED="$(security find-identity -v -p codesigning)"
if [[ -n "${NAVAJA_SIGN_IDENTITY:-}" ]]; then
  IDENTITY="$NAVAJA_SIGN_IDENTITY"
elif [[ "$INSTALLED" == *"$AUTHOR_IDENTITY"* ]]; then
  IDENTITY="$AUTHOR_IDENTITY"
else
  IDENTITY="-"
fi
# Apple solo certifica (notariza) lo que lleva sello de tiempo.
TIMESTAMP="--timestamp=none"
[[ "$IDENTITY" == "Developer ID"* ]] && TIMESTAMP="--timestamp"
APP="build/Navaja.app"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Navaja"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Navaja"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --options runtime "$TIMESTAMP" --entitlements Resources/Navaja.entitlements --sign "$IDENTITY" "$APP"
echo "Listo: $APP"
[[ "$IDENTITY" == "-" ]] && echo "Firmada ad hoc: macOS pedirá los permisos otra vez en cada compilación."

if [[ "${1:-}" == "install" ]]; then
  osascript -e 'quit app "Navaja"' 2>/dev/null || true
  rm -rf /Applications/Navaja.app
  ditto "$APP" /Applications/Navaja.app
  open /Applications/Navaja.app
  echo "Instalado en /Applications/Navaja.app"
fi
