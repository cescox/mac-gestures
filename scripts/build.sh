#!/bin/bash
#
# Builds the app and checks the things Xcode will not tell you: that the sandbox
# entitlement and the Dock-preference exception actually reached the bundle, and that the
# signature binds to a certificate rather than to a hash. A hash-bound signature costs a
# fresh Accessibility grant on every rebuild.
#
#   ./scripts/build.sh          build and check
#   ./scripts/build.sh --run    the same, then launch it and stream what it reports
#
# The engine is not built here. `swift test` builds and scores it without Xcode, a window
# or a trackpad, which is the point of keeping it in a package.

set -euo pipefail

cd "$(dirname "$0")/.."

SCHEME="App"
# The product is named once, in project.yml, and read from there.
PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' project.yml)"
APP=".build/xcode/Build/Products/Debug/${PRODUCT}.app"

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
    -configuration Debug -derivedDataPath .build/xcode -quiet build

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
    # Waited for, not just asked: `killall` is an async SIGTERM, and launching into a
    # still-dying instance gets the old one reactivated instead of the new one started.
    killall "$PRODUCT" 2>/dev/null || true
    while pgrep -qx "$PRODUCT"; do sleep 0.1; done
    open "$APP"
    echo
    echo "Streaming. Put a hand on the trackpad; ⌃C to stop."
    /usr/bin/log stream --predicate "subsystem == \"${BUNDLE_ID}\"" --style compact
fi
