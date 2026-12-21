<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/icon-dark.png">
    <img src=".github/readme/icon.png" width="128" height="128" alt="">
  </picture>
</p>

<h1 align="center">Gestures</h1>

<p align="center"><strong>Your gestures, the actions you choose.</strong></p>

<p align="center">Choose what your trackpad's multi-finger gestures do.</p>

<p align="center">
  <a href="https://github.com/cescox/mac-gestures/releases/latest"><strong>Download</strong></a>&nbsp;&nbsp;·&nbsp;&nbsp;<a href="#with-homebrew">Install with Homebrew</a>&nbsp;&nbsp;·&nbsp;&nbsp;macOS 15 or later
</p>

<p align="center">
  <a href="https://github.com/cescox/mac-gestures/releases/latest"><img src="https://img.shields.io/github/v/release/cescox/mac-gestures?label=release&color=blue" alt="Latest release"></a>
  <a href="https://github.com/cescox/mac-gestures/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/cescox/mac-gestures/ci.yml?branch=main&label=tests" alt="Tests on main"></a>
  <a href="https://github.com/cescox/mac-gestures/attestations"><img src="https://img.shields.io/badge/build%20provenance-attested-2088FF?logo=github" alt="Build provenance attested"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/window-dark.png">
    <img src=".github/readme/window-light.png" width="600" alt="The settings window, with three fingers tapping on its drawing of a trackpad while the row that tap runs, a middle click, is lit. Every other three-finger gesture has its own row and its own action.">
  </picture>
</p>

- **Only when you mean it.** A hand resting on the trackpad is never mistaken for a gesture.
- **Private.** One permission, no account, and the only connection is to GitHub, for updates.
- **At home on your Mac.** It lives in the menu bar, with one window shaped like System Settings, and your Mac's own gestures keep working.

Works with a MacBook's trackpad and with a Magic Trackpad.

## What your gestures can do

Anything you would reach for the keyboard to do, a gesture can do instead.

- Any keyboard shortcut, in any app: close a tab, switch windows, undo
- Your own Shortcuts, to automate whatever you like with one move
- A middle click, and a middle-button drag to move around in 3D and CAD apps
- Your favourite apps and websites, one gesture away
- Music and volume, without leaving what you are doing
- A screenshot, or a locked screen when you step away
- And much more

## Install

### With Homebrew

```sh
brew tap cescox/tap
brew trust --tap cescox/tap
brew install --cask gestures
```

Homebrew asks you to trust a tap it does not maintain, hence the second line. The cask also lets macOS open the app without asking first. New versions arrive with `brew upgrade`, or by themselves if you let Gestures update itself.

### As a download

Download the zip from [Releases](https://github.com/cescox/mac-gestures/releases), unzip it, and move Gestures to your Applications folder.

Gestures is not notarised, because that needs a paid Apple developer account, so macOS asks you to confirm the first time:

1. Open Gestures, and choose **Done** when macOS says it could not verify it.
2. In System Settings › Privacy & Security, choose **Open Anyway** next to Gestures.
3. Choose **Open Anyway** again, and confirm with Touch ID or your password.

Gestures updates itself from then on. It asks you first, and installs new versions while you're away from your Mac.

### Uninstall

Quit Gestures and drag it to the Trash, or run `brew uninstall --cask --zap gestures`. Then remove it from System Settings › Privacy & Security › Accessibility, called Device Control and Data Access from macOS 27.

## Privacy

- **One permission.** Accessibility, called Device Control and Data Access from macOS 27. Gestures uses it to see your gestures and to press keys or click for you. It does not read what you type.
- **One connection.** If you let it, Gestures asks GitHub once a day whether a new version is out, and downloads it from there. It sends nothing about you or your Mac. There is no account and no server of ours.
- **Sandboxed.** Gestures runs in the App Sandbox and reads the trackpad through Apple's public API: no private framework, no helper in the background, nothing installed outside the app.
- **Open source.** Every release is built from this repository.

## Questions

**What if macOS already uses a gesture?** Some trackpad settings take gestures for themselves, such as Look up on a three-finger tap or Mission Control on a four-finger swipe. Gestures marks those gestures and tells you which setting holds each one. Turn the setting off and the gesture is yours.

**Does it work with a Magic Mouse?** No, only with a trackpad.

**Something not working, or missing?** [Open an issue](https://github.com/cescox/mac-gestures/issues/new/choose).

## Build from source

You need Xcode 26 or later on macOS 26 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
git clone https://github.com/cescox/mac-gestures.git
cd mac-gestures
./scripts/build.sh --run
```

Signing, tests and how the code is laid out are in [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Made by Francesco Carrella. Released under the [GPLv3](LICENSE).
