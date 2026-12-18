#!/bin/bash
# Builds the Mac app for Intel and Apple silicon, signs it for the Mac App Store and makes the package to upload:
#   scripts/appstore-mac.sh [out folder]      BUILT=<Flamingo.app> signs a release build you already have
# Needs Apple Distribution and installer certificates and the profile (folders below). It doesn't upload or submit anything.
set -euo pipefail
cd "$(dirname "$0")/../apple"
KEYS=${KEYS:-$HOME/.appstoreconnect}; OUT=$(mkdir -p "${1:-build/appstore}" && cd "${1:-build/appstore}" && pwd)
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen); PASS="$KEYS/ios/dist.p12.pass"
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

# the certificates first, so a missing one doesn't cost a build
# On macOS 13 a new keychain sometimes can't find Apple's chain, however long you wait, so each one is tried on a small file first
keys() {
  security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true
  KC="$WORK/sign$(uuidgen).keychain-db"   # a new name each time: a bad one is remembered by its path
  security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"; security set-keychain-settings "$KC"   # stays open during the build
  security import "$KEYS/ios/dist.p12" -k "$KC" -P "$(cat "$PASS")" -T /usr/bin/codesign > /dev/null
  security import "$KEYS/temida/installer.p12" -k "$KC" -P "$(cat "$PASS")" -T /usr/bin/productbuild -T /usr/bin/productsign > /dev/null
  security import "$KEYS/wwdr-g3.cer" -k "$KC" > /dev/null   # Apple's own, which the certificates hang from
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
  security list-keychains -d user -s "$KC" $BEFORE
  WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Apple Distribution/ {print $2; exit}')
  INST=$(security find-identity -v "$KC" | awk -F'"' '/Mac Developer Installer/ {print $2; exit}')
  [ -n "$WHO" ] && [ -n "$INST" ] || { echo "a signing certificate is missing"; exit 1; }
  cp /bin/ls "$WORK/try"; codesign --force -s "$WHO" "$WORK/try" 2> /dev/null && echo "keychain ready after $n"
}
for n in 1 2 3 4 5 6 7 8 9 10; do keys && break; [ $n = 10 ] && { echo "codesign can't use the certificate"; exit 1; }; sleep 15; done   # macOS 13 needs a pause between tries

echo "1. build"
APP="$WORK/Flamingo.app"
if [ -n "${BUILT:-}" ]; then ditto "$BUILT" "$APP"; else
  "${XCODEGEN:-xcodegen}" > /dev/null
  xcodebuild build -quiet -scheme FlamingoMac -configuration Release -destination "generic/platform=macOS" -derivedDataPath "$WORK/dd" \
    COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= 2>&1 | grep -E "error:|BUILD" || true
  ditto "$WORK/dd/Build/Products/Release/Flamingo.app" "$APP"
fi
VERSION=$(defaults read "$APP/Contents/Info.plist" CFBundleShortVersionString)
[ "$(lipo -archs "$APP/Contents/MacOS/Flamingo" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || { echo "not a universal build"; exit 1; }

echo "2. sign $VERSION"
cp "$KEYS/flamingo/MAC.profile" "$APP/Contents/embedded.provisionprofile"; xattr -cr "$APP"; chmod -R a+rX "$APP"   # the store refuses files only we can read
# the store needs the app and team ids in the signature, as the profile has them
security cms -D -i "$KEYS/flamingo/MAC.profile" > "$WORK/p.plist"; cp Mac/Flamingo.entitlements "$WORK/e.plist"
TEAM=$(plutil -extract TeamIdentifier.0 raw "$WORK/p.plist")
/usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM.com.nulljosh.flamingo" -c "Add :com.apple.developer.team-identifier string $TEAM" "$WORK/e.plist"
codesign --force --options runtime --timestamp --entitlements "$WORK/e.plist" -s "$WHO" "$APP"
codesign --verify --strict "$APP"

echo "3. package"
productbuild --component "$APP" /Applications --sign "$INST" --keychain "$KC" "$OUT/Flamingo-$VERSION.pkg" > /dev/null
pkgutil --check-signature "$OUT/Flamingo-$VERSION.pkg" | sed -n 2,3p
echo "ready: $OUT/Flamingo-$VERSION.pkg"
