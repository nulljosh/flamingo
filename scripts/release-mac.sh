#!/bin/bash
# Builds the Mac app for Intel and Apple silicon, signs it with the Developer ID, has Apple notarize it, and makes a disk
# image anyone can open: scripts/release-mac.sh [out folder]
# Needs the Developer ID in ~/.appstoreconnect/devid (devid.p12 and its .pass) and `asc` signed in. It doesn't publish anything.
set -euo pipefail
cd "$(dirname "$0")/../apple"
ID_DIR=${ID_DIR:-$HOME/.appstoreconnect/devid}; OUT=$(mkdir -p "${1:-build/release}" && cd "${1:-build/release}" && pwd)
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen)
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

# the certificate first, so a bad one doesn't cost a build. On macOS 13 a new keychain sometimes can't find Apple's chain,
# however long you wait, so each one is tried on a small file first (as in appstore-mac.sh)
keys() {
  security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true
  KC="$WORK/sign$(uuidgen).keychain-db"   # a new name each time: a bad one is remembered by its path
  security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"; security set-keychain-settings "$KC"   # stays open during the build
  security import "$ID_DIR/devid.p12" -k "$KC" -P "$(cat "$ID_DIR/devid.p12.pass")" -T /usr/bin/codesign > /dev/null
  [ -f "$ID_DIR/g2.cer" ] && security import "$ID_DIR/g2.cer" -k "$KC" > /dev/null 2>&1 || true
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
  security list-keychains -d user -s "$KC" $BEFORE
  WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Developer ID Application/ {print $2; exit}')
  [ -n "$WHO" ] || { echo "no Developer ID found in $ID_DIR"; exit 1; }
  cp /bin/ls "$WORK/try"; codesign --force -s "$WHO" "$WORK/try" 2> /dev/null && echo "keychain ready after $n"
}
for n in 1 2 3 4 5 6 7 8 9 10; do keys && break; [ $n = 10 ] && { echo "codesign can't use the certificate"; exit 1; }; sleep 15; done   # macOS 13 needs a pause between tries

echo "1. build"
"${XCODEGEN:-xcodegen}" > /dev/null
xcodebuild build -quiet -scheme FlamingoMac -configuration Release -destination "generic/platform=macOS" -derivedDataPath "$WORK/dd" \
  COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= 2>&1 | grep -E "error:|BUILD" || true
APP="$WORK/Flamingo.app"; ditto "$WORK/dd/Build/Products/Release/Flamingo.app" "$APP"
VERSION=$(defaults read "$APP/Contents/Info.plist" CFBundleShortVersionString)
[ "$(lipo -archs "$APP/Contents/MacOS/Flamingo" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || { echo "not a universal build"; exit 1; }

echo "2. sign $VERSION"
codesign --force --options runtime --timestamp --entitlements Mac/Flamingo.entitlements -s "$WHO" "$APP"
codesign --verify --strict "$APP"

echo "3. disk image"
DMG="$OUT/Flamingo.dmg"   # the same name every time, so the site's download link never changes
mkdir "$WORK/dmg"; ditto "$APP" "$WORK/dmg/Flamingo.app"; ln -s /Applications "$WORK/dmg/Applications"
# our own blank image, mounted in the work folder, and the app checked once it's in there
M="$WORK/volume"; mkdir "$M"; rm -f "$DMG"
hdiutil create -quiet -size "$(($(du -sm "$WORK/dmg" | cut -f1) + 20))m" -fs HFS+ -volname Flamingo -o "$WORK/raw.dmg"
hdiutil attach -quiet -nobrowse -owners off -mountpoint "$M" "$WORK/raw.dmg"
OK=1; ditto --noextattr --norsrc "$WORK/dmg" "$M" && codesign --verify --deep --strict "$M/Flamingo.app" || OK=0
hdiutil detach -quiet "$M"; [ $OK = 1 ] || { echo "the app didn't copy cleanly"; exit 1; }
hdiutil convert -quiet "$WORK/raw.dmg" -format UDZO -o "$DMG"
codesign --timestamp -s "$WHO" "$DMG"

echo "4. notarize"
asc notarization submit --file "$DMG" --wait --output json | tee "$WORK/notary.json"
grep -q Accepted "$WORK/notary.json" || { echo "Apple didn't accept it"; exit 1; }
xcrun stapler staple -q "$DMG"
spctl -a -t open --context context:primary-signature "$DMG" && echo "ready: $DMG"
