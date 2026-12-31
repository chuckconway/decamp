#!/bin/bash
# Tests, then builds build/Decamp.app.
#   install     also copies it to /Applications and launches that copy
#   --release   universal, Developer ID signed and notarized: build/Decamp-<version>.zip
#               (needs Xcode, and NOTARY_PROFILE naming a `notarytool store-credentials` profile)
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:-}"
APP=build/Decamp.app

ARCHS=()
if [ "$MODE" = "--release" ]; then
    : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool keychain profile}"
    [ -z "$(git status --porcelain)" ] || { echo "Commit first, so the release matches a commit." >&2; exit 1; }
    ARCHS=(--arch arm64 --arch x86_64)
fi

swift test
swift build -c release ${ARCHS[@]+"${ARCHS[@]}"}
BIN="$(swift build -c release ${ARCHS[@]+"${ARCHS[@]}"} --show-bin-path)/Decamp"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
swift scripts/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

# The Accessibility grant is tied to the signature. A real identity keeps it across rebuilds; ad-hoc
# signing (-) works too, but macOS asks for the grant again after every build.
IDENTITY="${DECAMP_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | grep -o 'Developer ID Application: [^"]*' | head -1 || true)}"

if [ "$MODE" = "--release" ]; then
    [ -n "$IDENTITY" ] || { echo "No Developer ID Application certificate in the keychain." >&2; exit 1; }
    [ "$(lipo -archs "$APP/Contents/MacOS/Decamp" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || { echo "Not universal" >&2; exit 1; }
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(git rev-list --count HEAD)" "$APP/Contents/Info.plist"
    codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
    ZIP="build/Decamp-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist).zip"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    rm "$ZIP"  # zip again, so the download carries the stapled ticket and opens offline
    ditto -c -k --keepParent "$APP" "$ZIP"
    spctl --assess --type execute --verbose "$APP"
    # Attach both to the release. The website and chucksregard.com link to the one without a version.
    cp "$ZIP" build/Decamp.zip
    shasum -a 256 "$ZIP"
    exit 0
fi

codesign --force --options runtime --sign "${IDENTITY:--}" "$APP"
codesign --verify --strict "$APP"

if [ "$MODE" = "install" ]; then
    pkill -x Decamp || true
    while pgrep -x Decamp >/dev/null; do sleep 0.2; done
    rm -rf /Applications/Decamp.app
    ditto "$APP" /Applications/Decamp.app
    open /Applications/Decamp.app
fi
