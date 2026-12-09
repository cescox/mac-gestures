#!/bin/bash
#
# Signs a built app, and is the only thing here that does. Xcode builds every bundle ad hoc, which
# merges the entitlements; this signs it again with a certificate, keeping them.
#
#   ./scripts/sign.sh <app>            the release certificate if the keychain has it, else the
#                                      first Apple Development certificate, else ad hoc
#   ./scripts/sign.sh --release <app>  the release certificate, and stops without it
#   ./scripts/sign.sh --ad-hoc <app>   ad hoc
#
# SIGNING_IDENTITY names another certificate for the first two, or `-` for ad hoc.
#
# Accessibility is granted to a bundle identifier and the certificate that signed it, so every copy
# signed with one certificate shares one grant: a build from this checkout and the release installed
# in /Applications ask once between them. Ad hoc binds to the binary's hash, and each rebuild asks
# again.

set -euo pipefail

RELEASE="cescox Release Signing"

case "${1:-}" in
    --release | --ad-hoc) MODE="$1"; APP="${2:-}" ;;
    *)                    MODE=""; APP="${1:-}" ;;
esac
if [ ! -d "$APP" ]; then
    echo "usage: $0 [--release | --ad-hoc] <app>" >&2
    exit 2
fi

# The SHA-1 of the certificate named $1. Read without -v, which hides a self-signed certificate the
# system does not trust, as the release certificate is.
certificate() {
    security find-identity -p codesigning | awk -v name="\"$1\"" 'index($0, name) { print $2; exit }'
}

NAME="${SIGNING_IDENTITY:-}"
case "$MODE" in
    --ad-hoc)  NAME="-" ;;
    --release) NAME="${NAME:-$RELEASE}" ;;
    *)
        if [ -z "$NAME" ] && [ -n "$(certificate "$RELEASE")" ]; then NAME="$RELEASE"; fi
        # With -v here, so an expired certificate is passed over.
        if [ -z "$NAME" ]; then
            NAME="$(security find-identity -v -p codesigning \
                | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -n 1 || true)"
        fi
        if [ -z "$NAME" ]; then
            NAME="-"
            echo "⚠️  no Apple Development certificate in the keychain, so signing ad hoc, and every"
            echo "   rebuild needs Accessibility again. A free Apple ID gets one: Xcode › Settings ›"
            echo "   Accounts, then Manage Certificates"
        fi
        ;;
esac

IDENTITY="-"
if [ "$NAME" != "-" ]; then
    IDENTITY="$(certificate "$NAME")"
    if [ -z "$IDENTITY" ]; then
        echo "❌ no signing identity named \"${NAME}\" in the keychain"
        exit 1
    fi
fi

# Inside out: the app's signature seals the code it holds, so that is signed first.
#
# The updater's helpers first, then the updater, each on its own and never with --deep, which would
# give them the app's sandbox. Hardened like Sparkle's own signatures; Sparkle documents
# preserving only the downloader's entitlements.
SPARKLE="${APP}/Contents/Frameworks/Sparkle.framework"
if [ -d "$SPARKLE" ]; then
    for code in XPCServices/Installer.xpc Autoupdate Updater.app; do
        codesign --force --sign "$IDENTITY" --timestamp=none --options runtime "${SPARKLE}/Versions/B/${code}"
    done
    codesign --force --sign "$IDENTITY" --timestamp=none --options runtime \
        --preserve-metadata=entitlements "${SPARKLE}/Versions/B/XPCServices/Downloader.xpc"
    codesign --force --sign "$IDENTITY" --timestamp=none --options runtime "$SPARKLE"
fi

# Beside the executable sit the permission tool and, in Debug, the libraries Xcode splits the code
# into.
MAIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "${APP}/Contents/Info.plist")"
for code in "${APP}/Contents/MacOS/"*; do
    if [ "$(basename "$code")" = "$MAIN" ]; then continue; fi
    codesign --force --sign "$IDENTITY" --timestamp=none --preserve-metadata=entitlements,flags "$code"
done
codesign --force --sign "$IDENTITY" --timestamp=none --preserve-metadata=entitlements,flags "$APP"

REQUIREMENT="$(codesign -d -r- "$APP" 2>&1 | sed -n 's/^#* *designated => //p')"
if [ "$NAME" = "-" ]; then
    echo "✅ signed ad hoc"
elif [[ "$REQUIREMENT" == *"certificate leaf"* ]]; then
    echo "✅ signed with \"${NAME}\", which one Accessibility grant covers from build to build"
    echo "    ${REQUIREMENT}"
else
    echo "❌ signed with \"${NAME}\", but the signature does not bind to it:"
    echo "    ${REQUIREMENT}"
    exit 1
fi
