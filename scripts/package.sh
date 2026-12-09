#!/bin/bash
#
# Builds the app as it leaves this repository, for Apple silicon and Intel both, zipped in
# .build/package/:
#
#   ./scripts/package.sh            Release, the download, with its SHA-256 beside it
#   ./scripts/package.sh --dogfood  Dogfood, Release with the debug tools, which the UI suite drives
#
# CI builds both once, on one Xcode, and every later step tests or publishes these zips.
#
# Release is signed with the release certificate, and the script stops without it. SIGNING_IDENTITY
# names another certificate, or `-` for ad hoc, which only a fork's pull request should need: it is
# never given the certificate. Dogfood's zip is always ad hoc: under the release certificate it would
# inherit the Accessibility grant of every Mac it reached, debug tools and all. `build.sh --dogfood`
# is another matter: it never leaves this Mac, so it shares this Mac's grant.
#
# The certificate is self-signed, so the app is not notarised and macOS asks once before opening
# it. It stays the same from release to release: Accessibility is granted to the certificate, and
# a release signed with another one would make every person grant it again.

set -euo pipefail

cd "$(dirname "$0")/.."

case "${1:-}" in
    "")        CONFIGURATION="Release" ;;
    --dogfood) CONFIGURATION="Dogfood" ;;
    *)         echo "usage: $0 [--dogfood]" >&2; exit 2 ;;
esac

SIGNING="--release"
if [ "$CONFIGURATION" = "Dogfood" ]; then SIGNING="--ad-hoc"; fi
PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' project.yml)"
VERSION="$(sed -n 's/^ *MARKETING_VERSION: *"*\([^"]*\)"*/\1/p' project.yml)"
OUT=".build/package"
APP="${OUT}/Build/Products/${CONFIGURATION}/${PRODUCT}.app"
ZIP="${OUT}/${PRODUCT}-${VERSION}.zip"
if [ "$CONFIGURATION" = "Dogfood" ]; then ZIP="${OUT}/${PRODUCT}-${VERSION}-dogfood.zip"; fi

xcodegen generate --quiet
rm -rf "${OUT}/Build/Products/${CONFIGURATION}" "$ZIP" "${ZIP}.sha256"
# Ad hoc signing injects get-task-allow, which lets any debugger attach, so base injection is off.
# The generic destination builds for Apple silicon and Intel both; a Mac's own builds only its own.
xcodebuild -project App.xcodeproj -scheme App -configuration "$CONFIGURATION" \
    -derivedDataPath "$OUT" -destination 'generic/platform=macOS' -quiet build \
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
./scripts/sign.sh "$SIGNING" "$APP"
# Deep, to verify the updater's helpers too; only signing must never be deep.
codesign --verify --deep --strict "$APP"
ARCHS="$(lipo -archs "${APP}/Contents/MacOS/${PRODUCT}")"
if [[ "$ARCHS" != *arm64* || "$ARCHS" != *x86_64* ]]; then
    echo "❌ the app is built for ${ARCHS} only, not for Apple silicon and Intel both"
    exit 1
fi
# Plain `grep`, never `grep -q`: -q exits on the first match, the command before it takes
# SIGPIPE, and `pipefail` then reports a failure for a check that actually passed.
if ! codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep '"com.apple.security.app-sandbox" => true' > /dev/null; then
    echo "❌ the sandbox entitlement was lost in signing"
    exit 1
fi
if ! codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep -A2 '"com.apple.security.temporary-exception.shared-preference.read-only"' \
    | grep '"com.apple.dock"' > /dev/null; then
    echo "❌ the Dock's preferences are not readable: App/App.entitlements was lost in signing"
    exit 1
fi
if ! codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep -A2 '"com.apple.security.temporary-exception.mach-lookup.global-name"' \
    | grep -- '-spki"' > /dev/null; then
    echo "❌ the updater's installer is unreachable from the sandbox: App/App.entitlements was lost in signing"
    exit 1
fi
if ! codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep '"com.apple.security.network.client" => true' > /dev/null; then
    echo "❌ the app cannot reach GitHub for updates: the network entitlement was lost in signing"
    exit 1
fi
if codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep '"com.apple.security.get-task-allow"' > /dev/null; then
    echo "❌ the app carries get-task-allow, which lets any debugger attach"
    exit 1
fi
# Any key beyond these two and macOS kills the helper as it starts, as it would the app's copy.
HELPER_ENTITLEMENTS="$(mktemp)"
codesign -d --entitlements - --xml "${APP}/Contents/MacOS/PermissionTool" > "$HELPER_ENTITLEMENTS" 2>/dev/null
if [ "$(plutil -p "$HELPER_ENTITLEMENTS" | grep -c '=> true')" != 2 ] \
    || [ "$(plutil -p "$HELPER_ENTITLEMENTS" | grep -c '=>')" != 2 ] \
    || ! plutil -p "$HELPER_ENTITLEMENTS" | grep '"com.apple.security.inherit"' > /dev/null \
    || ! plutil -p "$HELPER_ENTITLEMENTS" | grep '"com.apple.security.app-sandbox"' > /dev/null; then
    echo "❌ the permission tool is not signed with exactly app-sandbox and inherit"
    exit 1
fi

ditto -c -k --keepParent "$APP" "$ZIP"
(cd "$OUT" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

echo "✅ ${ZIP}"
echo "   $(cat "${ZIP}.sha256")"
