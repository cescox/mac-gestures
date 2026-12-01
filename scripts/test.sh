#!/bin/bash
#
# Runs the tests the way CI runs them.
#
#   ./scripts/test.sh [app]           the engine and AppTests: headless, no window is opened
#   ./scripts/test.sh --ui [app]      the UI suite, which owns the cursor and keyboard while it runs
#   ./scripts/test.sh --smoke app     the one UI test a build without the debug tools can pass, which
#                                     CI runs against the download itself
#
# The tests are handed a built app rather than building one, so what they check is the bundle CI
# publishes, not a copy compiled for the test; without one, a Dogfood build from package.sh.
#
# Each run compiles its suite first. CI compiles both once per Xcode instead, and every Mac with
# that Xcode runs what was compiled:
#
#   ./scripts/test.sh --build-for-testing                       both suites, for Apple silicon and Intel
#   ./scripts/test.sh --without-building [--ui | --smoke] app   a suite that was compiled that way
#
# Test code is signed ad hoc and built into .build/test, apart from every other build.

set -euo pipefail

cd "$(dirname "$0")/.."

usage() {
    echo "usage: $0 [--without-building] [--ui | --smoke] [app] | --build-for-testing" >&2
    exit 2
}

COMPILE="yes"
SCHEME="Tests"
ONLY=""
APP=""
for arg in "$@"; do
    case "$arg" in
        --build-for-testing) COMPILE="only" ;;
        --without-building)  COMPILE="no" ;;
        --ui)                SCHEME="UITests" ;;
        --smoke)             SCHEME="UITests"; ONLY="AppUITests/DownloadTests" ;;
        -*)                  usage ;;
        *)                   APP="$arg" ;;
    esac
done
if [ -n "$ONLY" ] && [ -z "$APP" ]; then usage; fi

PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' project.yml)"
# This Mac's own architecture: given only the platform, xcodebuild warns that it picked one of two.
HERE="platform=macOS,arch=$(uname -m)"

# Compiles a scheme's tests into one archive, which a Mac with the same Xcode runs without the
# source or the project.
compile() {
    rm -rf ".build/test/$1.xctestproducts"
    xcodebuild build-for-testing -project App.xcodeproj -scheme "$1" -destination "$2" \
        -derivedDataPath .build/test -testProductsPath ".build/test/$1.xctestproducts" -quiet \
        CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=
}

if [ "$COMPILE" != "no" ]; then xcodegen generate --quiet; fi
if [ "$COMPILE" = "only" ]; then
    # The generic destination, so Intel as well: a Mac's own builds only its own architecture.
    compile Tests 'generic/platform=macOS'
    compile UITests 'generic/platform=macOS'
    exit 0
fi
if [ "$COMPILE" = "yes" ]; then compile "$SCHEME" "$HERE"; fi

if [ -z "$APP" ]; then
    ./scripts/package.sh --dogfood
    APP=".build/package/Build/Products/Dogfood/${PRODUCT}.app"
fi

# Through xcbeautify where it is installed, as it is on every runner: xcodebuild's own log buries
# the failures.
readable() {
    if command -v xcbeautify > /dev/null; then
        xcbeautify ${GITHUB_ACTIONS:+--renderer github-actions}
    else
        cat
    fi
}

STARTED="$(mktemp)"

# The tests read the app's path from their environment: xcodebuild hands the test runner every
# variable named with this prefix, without the prefix. A test that hangs fails after two minutes
# and the run goes on, rather than holding the whole job until it is cancelled.
STATUS=0
TEST_RUNNER_APP_UNDER_TEST="$(cd "$(dirname "$APP")" && pwd)/$(basename "$APP")" \
xcodebuild test-without-building -testProductsPath ".build/test/${SCHEME}.xctestproducts" \
    -destination "$HERE" -derivedDataPath .build/test ${ONLY:+-only-testing:"$ONLY"} \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 120 \
    -maximum-test-execution-time-allowance 120 2>&1 \
    | readable || STATUS=$?

# A crash in a process the app starts fails no test, so it is looked for. Not after AppTests,
# which kill the permission check on purpose.
if [ "$SCHEME" = "UITests" ]; then
    CRASHES="$(find ~/Library/Logs/DiagnosticReports -newer "$STARTED" \
        \( -name "${PRODUCT}*" -o -name 'PermissionCheck*' \) 2>/dev/null || true)"
    if [ -n "$CRASHES" ]; then
        echo "❌ the app or its permission check crashed:"
        echo "$CRASHES"
        STATUS=1
    fi
fi
exit "$STATUS"
