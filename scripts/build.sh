#!/bin/bash
#
# Builds the app and checks the things Xcode will not tell you: that the sandbox
# entitlement and the Dock-preference exception actually reached the bundle, and that the
# signature binds to a certificate rather than to a hash. A hash-bound signature, which is what
# a Mac without an Apple Development certificate gets, costs a fresh Accessibility grant on
# every rebuild.
#
#   ./scripts/build.sh            build Debug and check
#   ./scripts/build.sh --run      the same, then launch it and stream what it reports
#   ./scripts/build.sh --dogfood  build Dogfood and check, then install it in /Applications
#                                 in place of every copy running
#
# The engine is not built here. `swift test` builds and scores it without Xcode, a window
# or a trackpad, which is the point of keeping it in a package.

set -euo pipefail

cd "$(dirname "$0")/.."

case "${1:-}" in
    "" | --run | --dogfood) ;;
    *) echo "usage: $0 [--run | --dogfood]" >&2; exit 2 ;;
esac

# The app builds against the macOS 26 SDK, which only Xcode 26 or later carries.
XCODE="$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode //p' || true)"
if [ -z "$XCODE" ]; then
    echo "❌ needs Xcode 26 or later, and xcode-select points at the Command Line Tools:"
    echo "   install Xcode, then  sudo xcode-select -s /Applications/Xcode.app"
    exit 1
elif [ "${XCODE%%.*}" -lt 26 ]; then
    echo "❌ needs Xcode 26 or later; xcode-select points at Xcode ${XCODE}"
    exit 1
fi

SCHEME="App"
# The product is named once, in project.yml, and read from there.
PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' project.yml)"
# Dogfood is the build left running all day; project.yml says why it is not Debug.
CONFIGURATION="Debug"
if [ "${1:-}" = "--dogfood" ]; then CONFIGURATION="Dogfood"; fi
APP=".build/xcode/Build/Products/${CONFIGURATION}/${PRODUCT}.app"

# Quits every running copy of the app, whichever build it is, and returns once each has gone.
# Two running at once would both act on every gesture, and launching into one still quitting gets
# it reactivated instead of the new one started. Matched by the bundle's executable path and
# stopped by pid, never by name, since a name match can reach processes that are not this app.
# Forced after a few seconds, so a copy that will not quit cannot hang the script.
quit_running_copies() {
    local pids
    pids="$(pgrep -f "/${PRODUCT}.app/Contents/MacOS/${PRODUCT}\$" || true)"
    for pid in $pids; do kill "$pid"; done
    for pid in $pids; do
        for _ in $(seq 50); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
        if kill -0 "$pid" 2>/dev/null; then kill -9 "$pid"; fi
        while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
    done
}

# ── Build ─────────────────────────────────────────────────────────────────────

# The project is generated rather than committed: its contents depend on the name of the
# directory it is generated in, so a committed copy is one person's checkout baked into the
# repo. `project.yml` is the source, and this is what makes a fresh clone buildable.
if [ ! -d "${SCHEME}.xcodeproj" ] || [ project.yml -nt "${SCHEME}.xcodeproj/project.pbxproj" ]; then
    if ! command -v xcodegen >/dev/null; then
        echo "❌ the Xcode project is generated from project.yml by XcodeGen:  brew install xcodegen"
        exit 1
    fi
    xcodegen generate --quiet
fi

# The team of the first Apple Development certificate in the keychain, or $DEVELOPMENT_TEAM.
# Without either the build is signed ad hoc: it runs, but every rebuild needs Accessibility again.
signing_team() {
    local name
    name="$(security find-identity -v -p codesigning \
        | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -n 1)"
    [ -n "$name" ] || return 0
    security find-certificate -c "$name" -p | openssl x509 -noout -subject -nameopt multiline \
        | sed -n 's/^ *organizationalUnitName *= *//p'
}
TEAM="${DEVELOPMENT_TEAM:-$(signing_team || true)}"
if [ -n "$TEAM" ]; then
    SIGNING=(DEVELOPMENT_TEAM="$TEAM")
else
    SIGNING=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
    echo "⚠️  no Apple Development certificate in the keychain, so signing ad hoc. A free Apple ID"
    echo "   gets one: Xcode › Settings › Accounts, then Manage Certificates"
fi

# For this Mac alone: without a destination xcodebuild warns that it picked one of several.
xcodebuild -project "${SCHEME}.xcodeproj" -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath .build/xcode -quiet build "${SIGNING[@]}"

# Mandatory after a build, not tidiness: macOS keys its icon cache on the bundle, and a
# rebuild that changes only the icon does not always move that key. The Dock and Finder
# then serve the previous artwork with nothing to say they are stale. Touching the bundle
# is what invalidates it — `killall Dock` and `lsregister -f` were both measured not to.
touch "$APP"

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${APP}/Contents/Info.plist")"

# ── Check ─────────────────────────────────────────────────────────────────────

# Plain `grep`, never `grep -q`: -q exits on the first match, plutil takes SIGPIPE, and
# `pipefail` then reports a failure for a check that actually passed.
if codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep '"com.apple.security.app-sandbox" => true' > /dev/null; then
    echo "✅ sandbox on"
else
    echo "❌ sandbox NOT on — the entitlement the whole App Store case rests on"
    exit 1
fi

# The Dock's domain is read through a sandbox exception that lives in a file Xcode merges with
# the build-setting entitlements. A merge that quietly dropped it would leave every swipe down
# reading as App Exposé's, so it is checked as the sandbox is.
if codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - \
    | grep -A2 '"com.apple.security.temporary-exception.shared-preference.read-only"' \
    | grep '"com.apple.dock"' > /dev/null; then
    echo "✅ dock preferences readable — the Mission Control and App Exposé switches"
else
    echo "❌ dock preferences NOT readable — App/App.entitlements did not reach the bundle"
    exit 1
fi

REQUIREMENT="$(codesign -d -r- "$APP" 2>&1 | sed -n 's/^#* *designated => //p')"
# Tested for positively, never inferred from the absence of `cdhash`: a requirement this
# script cannot parse would otherwise print the tick. The line is echoed either way, so a
# reader can see what the signature actually bound to.
if [[ -z "$REQUIREMENT" ]]; then
    echo "❌ could not read the designated requirement — cannot tell what the signature binds to"
    exit 1
elif [[ "$REQUIREMENT" == *"leaf[subject."* ]]; then
    echo "✅ signature binds to a certificate — one Accessibility grant covers rebuilds"
    echo "    ${REQUIREMENT}"
else
    echo "⚠️  signature does not bind to a certificate — every rebuild will need Accessibility again:"
    echo "    ${REQUIREMENT}"
fi

echo
echo "Built ${APP}"
if [ -z "${1:-}" ]; then
    echo
    echo "Launch it:  open ${APP}"
    echo "Or build, launch and stream what it reports:  ./scripts/build.sh --run"
fi
echo
echo "It asks for Accessibility on its first launch. If macOS still asks after a rebuild:"
echo "  tccutil reset Accessibility ${BUNDLE_ID}"

# ── Run ───────────────────────────────────────────────────────────────────────

if [ "${1:-}" = "--run" ]; then
    quit_running_copies
    open "$APP"
    echo
    echo "Streaming. Put a hand on the trackpad; ⌃C to stop."
    /usr/bin/log stream --predicate "subsystem == \"${BUNDLE_ID}\"" --style compact
fi

# ── Install ───────────────────────────────────────────────────────────────────

if [ "${1:-}" = "--dogfood" ]; then
    INSTALLED="/Applications/${PRODUCT}.app"
    quit_running_copies
    rm -rf "$INSTALLED"
    ditto "$APP" "$INSTALLED"
    open "$INSTALLED"
    echo
    echo "Installed and launched ${INSTALLED}"
fi
