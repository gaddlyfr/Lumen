#!/bin/bash
# Builds a universal zip locally. With a Developer ID and a Keychain profile, notarizes it first.
set -euo pipefail

if [[ $# != 1 ]]; then
    echo "Użycie: scripts/release.sh KATALOG_WYNIKOWY" >&2
    exit 2
fi
if [[ -n ${LUMEN_DEVELOPER_ID:-} || -n ${LUMEN_NOTARY_PROFILE:-} ]]; then
    : "${LUMEN_DEVELOPER_ID:?Wskaż certyfikat Developer ID Application}"
    : "${LUMEN_NOTARY_PROFILE:?Wskaż profil notarytool zapisany w Pęku kluczy}"
fi
mkdir -p "$1"
output=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

xcodegen generate --quiet
xcodebuild -scheme Lumen -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$work/derived" -jobs 4 SYMROOT="$work/products" OBJROOT="$work/obj" \
    DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES build
app="$work/products/Release/Lumen.app"
saver="$app/Contents/Resources/Lumen.saver"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")

for executable in "$app/Contents/MacOS/Lumen" "$saver/Contents/MacOS/Lumen"; do
    lipo "$executable" -verify_arch arm64
    lipo "$executable" -verify_arch x86_64
    nm -ap "$executable" > "$work/symbols"
    if grep -q ' OSO ' "$work/symbols"; then
        echo 'W paczce została mapa debugera.' >&2
        exit 1
    fi
done
if LC_ALL=C grep -rlaiE '[/]Users[/]|[/]home[/]' "$app" > "$work/private-files"; then
    echo 'W pakiecie znaleziono prywatną ścieżkę lub identyfikator.' >&2
    cat "$work/private-files" >&2
    exit 1
fi

xattr -cr "$app"
archive="$work/Lumen-$version.zip"
if [[ -n ${LUMEN_DEVELOPER_ID:-} ]]; then
    codesign --force --options runtime --timestamp --sign "$LUMEN_DEVELOPER_ID" "$saver"
    codesign --force --options runtime --timestamp --entitlements scripts/Lumen.entitlements \
        --sign "$LUMEN_DEVELOPER_ID" "$app"
    codesign --verify --deep --strict "$app"
    ditto -c -k --norsrc --keepParent "$app" "$work/notary.zip"
    xcrun notarytool submit "$work/notary.zip" --keychain-profile "$LUMEN_NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
fi
codesign --verify --deep --strict "$app"
ditto -c -k --norsrc --keepParent "$app" "$archive"
unzip -tq "$archive"
target="$output/${archive##*/}"
if [[ -e "$target" ]]; then
    echo "Paczka już istnieje: $target" >&2
    exit 1
fi
mv "$archive" "$target"
shasum -a 256 "$target"
