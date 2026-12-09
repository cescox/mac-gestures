#!/bin/bash
#
# Writes the Homebrew cask for a release into a clone of the tap, and prints its token:
#
#   ./scripts/cask.sh <version> <sha256> <tap>
#
# The cask takes the quarantine flag off the installed app: the build is signed but not
# notarised, so macOS would otherwise refuse to open it. The app updates itself, so the cask says
# so and reads the app's own feed; `brew upgrade` then replaces only a copy older than the cask. The
# updater's installer runs outside the sandbox and leaves a folder in Caches, which zap removes too.

set -euo pipefail

VERSION="$1"
SHA256="$2"
TAP="$3"
ROOT="$(dirname "$0")/.."
PRODUCT="$(sed -n 's/^ *APP_NAME: *//p' "${ROOT}/project.yml")"
TOKEN="$(echo "$PRODUCT" | tr '[:upper:]' '[:lower:]')"
BUNDLE_ID="com.cescox.${TOKEN}"
REPO="${GITHUB_REPOSITORY:-$(git -C "$ROOT" remote get-url origin | sed -E 's#.*github\.com[:/]##; s#\.git$##')}"

mkdir -p "${TAP}/Casks"
cat > "${TAP}/Casks/${TOKEN}.rb" <<CASK
cask "${TOKEN}" do
  version "${VERSION}"
  sha256 "${SHA256}"

  url "https://github.com/${REPO}/releases/download/v#{version}/${PRODUCT}-#{version}.zip"
  name "${PRODUCT}"
  desc "Choose what your trackpad's multi-finger gestures do"
  homepage "https://github.com/${REPO}"

  livecheck do
    url "https://github.com/${REPO}/releases/latest/download/appcast.xml"
    strategy :sparkle
  end

  auto_updates true
  depends_on macos: :sequoia

  app "${PRODUCT}.app"

  postflight_steps do
    run "/usr/bin/xattr", args: ["-d", "com.apple.quarantine", "{{appdir}}/${PRODUCT}.app"], must_succeed: false
  end

  uninstall quit: "${BUNDLE_ID}"

  zap trash: [
    "~/Library/Caches/${BUNDLE_ID}",
    "~/Library/Containers/${BUNDLE_ID}",
  ]

  caveats <<~EOS
    ${PRODUCT} asks for Accessibility on its first launch (Device Control and Data Access
    from macOS 27): it uses it to see your gestures and to click or press keys for you.
    The cask removed macOS's quarantine flag, so Gatekeeper does not ask before it opens.
  EOS
end
CASK

echo "$TOKEN"
