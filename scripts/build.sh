#!/bin/bash
#
# Builds the app and checks the things Xcode will not tell you: that the sandbox
# entitlement and the Dock-preference exception actually reached the bundle, and that the
# signature binds to a certificate rather than to a hash. A hash-bound signature costs a
# fresh Accessibility grant on every rebuild.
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
        echo "❌ ${SCHEME}.xcodeproj is generated from project.yml — brew install xcodegen"
        exit 1
    fi
    xcodegen generate --quiet
fi

xcodebuild -project "${SCHEME}.xcodeproj" -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" -derivedDataPath .build/xcode -quiet build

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
echo
echo "  open ${APP}"
echo "  /usr/bin/log stream --predicate 'subsystem == \"${BUNDLE_ID}\"' --style compact"
echo
echo "If the grant looks stuck after a re-sign:  tccutil reset All ${BUNDLE_ID}"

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
