#!/bin/bash
#
# Writes the feed the app reads to find a new version, for the download `scripts/package.sh` just
# built, into .build/package/appcast.xml:
#
#   SPARKLE_ED_KEY=<private key> ./scripts/appcast.sh
#
# The feed lists that version alone, signed with the key whose public half the app carries, so an
# update nobody signed with it is refused. It is published with the release, and the app reads it
# from whichever release is the latest: publishing a release is what offers it.
#
# Offered in stages: the app's scheduled check reaches one more of seven groups of Macs each day, so
# a broken release can be replaced before most have it. Check for Updates gets it at once.

set -euo pipefail

cd "$(dirname "$0")/.."

if [ -z "${SPARKLE_ED_KEY:-}" ]; then
    echo "❌ no SPARKLE_ED_KEY: the feed cannot be signed" >&2
    exit 1
fi

PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' project.yml)"
VERSION="$(sed -n 's/^ *MARKETING_VERSION: *"*\([^"]*\)"*/\1/p' project.yml)"
REPO="${GITHUB_REPOSITORY:-$(git remote get-url origin | sed -E 's#.*github\.com[:/]##; s#\.git$##')}"
OUT=".build/package"
ZIP="${OUT}/${PRODUCT}-${VERSION}.zip"
# Sparkle's own tools, which Swift Package Manager fetched and checked with the framework.
TOOLS="${OUT}/SourcePackages/artifacts/sparkle/Sparkle/bin"

# A folder holding the zip alone, since the tool lists every archive it finds, and no earlier feed,
# which it would add to rather than replace.
FOLDER="$(mktemp -d)"
cp "$ZIP" "$FOLDER/"
rm -f "${OUT}/appcast.xml"
echo "$SPARKLE_ED_KEY" | "${TOOLS}/generate_appcast" --ed-key-file - \
    --download-url-prefix "https://github.com/${REPO}/releases/download/v${VERSION}/" \
    --phased-rollout-interval 86400 \
    -o "${OUT}/appcast.xml" "$FOLDER"
rm -rf "$FOLDER"

if ! grep 'sparkle:edSignature=' "${OUT}/appcast.xml" > /dev/null; then
    echo "❌ the feed carries no signature"
    exit 1
fi
echo "✅ ${OUT}/appcast.xml"
