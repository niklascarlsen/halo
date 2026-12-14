#!/bin/sh
# Builds Halo.app (Release) from project.yml with Xcode, which also signs it, and optionally
# installs it to ~/Applications and relaunches it. A local build has version 0.0.0 and does
# not update itself.
#
# Usage: scripts/build-app.sh [--install]
# Needs Xcode and XcodeGen. Signs with the Developer ID identity that project.yml names, or
# else with another Developer ID or Apple Development identity from the keychain, or else ad
# hoc (Accessibility must then be granted again after each build).
set -eu

cd "$(dirname "$0")/.."
DERIVED_DATA=build/DerivedData
APP="build/Halo.app"

# By certificate hash: `security` escapes non-ASCII characters in the names.
find_identity() {
    security find-identity -v -p codesigning | awk -v kind="$1" '$0 ~ kind { print $2; exit }'
}
OTHER="$(find_identity "Developer ID Application")"
OTHER="${OTHER:-$(find_identity "Apple Development")}"
if security find-identity -v -p codesigning | grep -q "Developer ID Application.*(Y73L89C4AK)"; then
    SIGNING=""
elif [ -n "$OTHER" ]; then
    SIGNING="CODE_SIGN_IDENTITY=$OTHER DEVELOPMENT_TEAM="
else
    echo "No signing identity found; signing ad hoc" >&2
    # Without the hardened runtime: with it, macOS refuses to load a framework whose
    # signature has no team, and Sparkle is one.
    SIGNING="CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO"
fi

xcodegen generate --quiet
# shellcheck disable=SC2086
xcodebuild -quiet -project Halo.xcodeproj -scheme Halo -configuration Release \
    -destination 'platform=macOS' -derivedDataPath "$DERIVED_DATA" $SIGNING build
rm -rf "$APP"
cp -R "$DERIVED_DATA/Build/Products/Release/Halo.app" "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP"

if [ "${1:-}" = "--install" ]; then
    mkdir -p "$HOME/Applications"
    pkill -x Halo 2>/dev/null || true
    # Opening while the old process still quits fails (LaunchServices error -600).
    while pgrep -x Halo >/dev/null; do sleep 0.1; done
    rm -rf "$HOME/Applications/Halo.app"
    cp -R "$APP" "$HOME/Applications/Halo.app"
    open "$HOME/Applications/Halo.app"
    echo "Installed and launched ~/Applications/Halo.app"
fi
