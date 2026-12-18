#!/bin/bash
# Signs the iPhone app that GitHub built (artifact "ios-store" of the apps workflow) and makes the .ipa to upload:
#   scripts/appstore-ios.sh <Flamingo-unsigned.zip> [out folder]
# GitHub builds it because the store wants the newest Xcode; the certificates never leave this Mac. It doesn't upload or submit.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
KEYS=${KEYS:-$HOME/.appstoreconnect}; ZIP=$1; OUT=$(mkdir -p "${2:-build/appstore}" && cd "${2:-build/appstore}" && pwd)
PROFILE=$KEYS/flamingo/IOS.mobileprovision; PASS="$KEYS/ios/dist.p12.pass"
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen)
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

mkdir "$WORK/Payload"; ditto -x -k "$ZIP" "$WORK/Payload"; APP="$WORK/Payload/Flamingo.app"
[ "$(defaults read "$APP/Info.plist" CFBundleIdentifier)" = com.nulljosh.flamingo ] || { echo "not Flamingo"; exit 1; }
VERSION=$(defaults read "$APP/Info.plist" CFBundleShortVersionString)
# On macOS 13 a new keychain sometimes can't find Apple's chain, however long you wait, so each one is tried on a small file first
keys() {
  security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true
  KC="$WORK/sign$(uuidgen).keychain-db"   # a new name each time: a bad one is remembered by its path
  security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"; security set-keychain-settings "$KC"   # stays open during the build
  security import "$KEYS/ios/dist.p12" -k "$KC" -P "$(cat "$PASS")" -T /usr/bin/codesign > /dev/null
  security import "$KEYS/wwdr-g3.cer" -k "$KC" > /dev/null   # Apple's own, which the certificates hang from
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
  security list-keychains -d user -s "$KC" $BEFORE
  WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Apple Distribution/ {print $2; exit}')
  [ -n "$WHO" ] || { echo "a signing certificate is missing"; exit 1; }
  cp /bin/ls "$WORK/try"; codesign --force -s "$WHO" "$WORK/try" 2> /dev/null && echo "keychain ready after $n"
}
for n in 1 2 3 4 5 6 7 8 9 10; do keys && break; [ $n = 10 ] && { echo "codesign can't use the certificate"; exit 1; }; sleep 15; done   # macOS 13 needs a pause between tries
cp "$PROFILE" "$APP/embedded.mobileprovision"; xattr -cr "$APP"; chmod -R a+rX "$APP"   # the store refuses files only we can read
security cms -D -i "$PROFILE" > "$WORK/p.plist"; plutil -extract Entitlements xml1 -o "$WORK/e.plist" "$WORK/p.plist"
# the Home Screen widget has an app id and a profile of its own, and is signed before the app around it
W="$APP/PlugIns/FlamingoWidget.appex"; WP=$KEYS/flamingo/WIDGET.mobileprovision
# the profiles allow any keychain group of ours; each gets just the ones the project gives it
groups() { plutil -replace keychain-access-groups -json "$(plutil -extract keychain-access-groups json -o - "$HERE/../apple/Widget/$1.entitlements")" "$2"; }
if [ -d "$W" ]; then
  [ -f "$WP" ] || { echo "no profile for the widget: $WP"; exit 1; }
  security cms -D -i "$WP" > "$WORK/w.plist"; plutil -extract Entitlements xml1 -o "$WORK/we.plist" "$WORK/w.plist"
  groups App "$WORK/e.plist"; groups Widget "$WORK/we.plist"
  cp "$WP" "$W/embedded.mobileprovision"; codesign --force --timestamp --entitlements "$WORK/we.plist" -s "$WHO" "$W"
fi
find "$APP" \( -name "*.framework" -o -name "*.dylib" \) -prune -exec codesign --force --timestamp -s "$WHO" {} \;
codesign --force --timestamp --entitlements "$WORK/e.plist" -s "$WHO" "$APP"
codesign --verify --strict "$APP"
(cd "$WORK" && rm -f "$OUT/Flamingo-$VERSION.ipa" && zip -qry "$OUT/Flamingo-$VERSION.ipa" Payload)
echo "ready: $OUT/Flamingo-$VERSION.ipa"
