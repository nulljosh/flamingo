#!/bin/bash
# Signs the iPhone app that GitHub built (artifact "ios-store" of the apps workflow) and makes the .ipa to upload:
#   scripts/appstore-ios.sh <Flamingo-unsigned.zip> [out folder]
# GitHub builds it because the store wants the newest Xcode; the certificates never leave this Mac. It doesn't upload or submit.
set -euo pipefail
KEYS=${KEYS:-$HOME/.appstoreconnect}; ZIP=$1; OUT=$(mkdir -p "${2:-build/appstore}" && cd "${2:-build/appstore}" && pwd)
PROFILE=$KEYS/flamingo/IOS.mobileprovision; PASS="$KEYS/ios/dist.p12.pass"
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen)
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

mkdir "$WORK/Payload"; ditto -x -k "$ZIP" "$WORK/Payload"; APP="$WORK/Payload/Flamingo.app"
[ "$(defaults read "$APP/Info.plist" CFBundleIdentifier)" = com.nulljosh.flamingo ] || { echo "not Flamingo"; exit 1; }
VERSION=$(defaults read "$APP/Info.plist" CFBundleShortVersionString)
security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"
security import "$KEYS/ios/dist.p12" -k "$KC" -P "$(cat "$PASS")" -T /usr/bin/codesign > /dev/null
security import "$KEYS/wwdr-g3.cer" -k "$KC" > /dev/null   # Apple's own, which the two certificates hang from
security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
security list-keychains -d user -s "$KC" $BEFORE
WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Apple Distribution/ {print $2; exit}')
[ -n "$WHO" ] || { echo "no Apple Distribution certificate"; exit 1; }
cp "$PROFILE" "$APP/embedded.mobileprovision"; xattr -cr "$APP"
security cms -D -i "$PROFILE" > "$WORK/p.plist"; plutil -extract Entitlements xml1 -o "$WORK/e.plist" "$WORK/p.plist"
find "$APP" \( -name "*.framework" -o -name "*.dylib" \) -prune -exec codesign --force --timestamp -s "$WHO" {} \;
codesign --force --timestamp --entitlements "$WORK/e.plist" -s "$WHO" "$APP"
codesign --verify --strict "$APP"
(cd "$WORK" && rm -f "$OUT/Flamingo-$VERSION.ipa" && zip -qry "$OUT/Flamingo-$VERSION.ipa" Payload)
echo "ready: $OUT/Flamingo-$VERSION.ipa"
