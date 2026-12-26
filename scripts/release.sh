#!/bin/bash
# Deja en dist/ el zip para una release de GitHub, con su suma SHA-256.
#   ./scripts/release.sh
#
# Para que se abra sin avisos en otros Macs hace falta la firma de pago de Apple:
#   NAVAJA_SIGN_IDENTITY="Developer ID Application: …" NAVAJA_NOTARY_PROFILE=navaja ./scripts/release.sh
# El perfil se crea una vez con `xcrun notarytool store-credentials navaja`.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
ZIP="Navaja-$VERSION.zip"

# Sin una firma de distribución se publica ad hoc: un certificado de
# desarrollo solo vale en los Macs de su equipo.
NAVAJA_SIGN_IDENTITY="${NAVAJA_SIGN_IDENTITY:--}" ./build.sh

rm -rf dist && mkdir dist
ditto -c -k --norsrc --keepParent build/Navaja.app "dist/$ZIP"
if [[ -n "${NAVAJA_NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "dist/$ZIP" --keychain-profile "$NAVAJA_NOTARY_PROFILE" --wait
  xcrun stapler staple build/Navaja.app
  ditto -c -k --norsrc --keepParent build/Navaja.app "dist/$ZIP"
fi
(cd dist && shasum -a 256 "$ZIP" | tee "$ZIP.sha256")
echo "Para publicarla: gh release create v$VERSION dist/$ZIP dist/$ZIP.sha256 --title \"Navaja $VERSION\" --generate-notes"
