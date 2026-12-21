# Working on Gestures

Issues and pull requests are welcome. For anything bigger than a fix, open an issue first, so we can agree on the approach before you write the code.

## Build and run

You need Xcode 26 or later on macOS 26 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The app runs on macOS 15, but Xcode crashes there compiling its icon.

The build is signed with the Apple Development certificate in your keychain, so Accessibility stays granted from one build to the next. A free Apple ID is enough to get one: add it in Xcode › Settings › Accounts, then create the certificate under Manage Certificates. Without a certificate the build still works, but macOS asks for the permission again after every build. To sign with another certificate, run `SIGNING_IDENTITY="<its name>" ./scripts/build.sh`.

```sh
./scripts/build.sh           # build and check
./scripts/build.sh --run     # the same, then launch it and stream what it reports
./scripts/build.sh --dogfood # a release build that keeps the debug tools, installed in /Applications
```

## Tests

```sh
swift test                # the engine: no Xcode project, no window, no trackpad
./scripts/test.sh         # the engine and the app's own tests, the way CI runs them: headless, no window
./scripts/test.sh --ui    # the UI suite, which drives the real window
```

Recognition is tested against 44 recordings of real hands on a trackpad, in `Tests/RecognitionTests/Corpus/Recordings`: taps, swipes and clicks with a thumb or a palm resting beside them, fingers that wobble, drumming, typing, scrolling and pointing. Each gesture has to read as the one recorded, and in the typing, scrolling and pointing no tap may fire. A change to recognition is not done until they all pass.

The scripts test a built app rather than building one for the tests, which is how CI tests the build it publishes: given no app, they build Dogfood with `scripts/package.sh` first. CI builds the app once, compiles the tests once for each Xcode it runs them with, and runs every suite against that build: on macOS 15, 26 and 27 and on an Intel Mac for a new version, on macOS 27 for anything else. `.github/workflows/ci.yml` says how. The UI suite takes over the cursor and keyboard while it runs. To run it locally, step away from the Mac with the screen unlocked, and quit any installed copy of Gestures first: it shares the bundle identifier.

## Layout

- **`Sources/`** is the engine, a Swift package that builds and tests with `swift test` alone. `Recognition` turns touch samples into taps and gestures, and imports only Foundation. `Trackpads` is everything that touches macOS to read a touch. `Clocks` is the timer `Trackpads` and the app run on; the engine is only ever handed the time. `Recordings` writes the raw touch stream to disk in debug builds, in `~/Library/Containers/com.cescox.gestures/Data/Library/Application Support/Recordings/`, so a gesture that went wrong can be read back afterwards.
- **`App/`** is the app. `project.yml` is the source of truth; `App.xcodeproj` is generated from it by the build script and never committed. `AppTests/Unit` checks what `App/` computes without launching anything; `AppTests/UI` drives the built app.

## Releases

In one commit, set `MARKETING_VERSION` in `project.yml` and add a section for that version at the top of `CHANGELOG.md`, saying what changed for someone using the app. The same commit brings `README.md` up to date with the section, and when the window looks different, redraws its pictures with `./scripts/readme-images.swift <debug app>`: it starts the app from no stored preference with the same gestures bound, so a picture is redrawn rather than restaged. Push it to `main`. That is the whole release: the *CI* workflow builds the zip once with `scripts/package.sh`, signed with the release certificate, tests it on every supported macOS and on an Intel Mac, and only then releases that same zip as `v` followed by the version, tagging the commit. It then points the cask in [cescox/homebrew-tap](https://github.com/cescox/homebrew-tap) at it, installs it from the tap on a Mac, and uninstalls it. The section becomes the release page's text and what the update window shows; without one, CI refuses the push. A push or pull request that leaves the version alone is tested on macOS 27 only and never released; run the workflow by hand to test a branch on every Mac. Should GitHub find no Mac for a job, the *Retry* workflow runs it again, up to eight attempts; a job that ran and failed is left red. Should the tap or the install fail, re-run that run: the release stays as it is.

The version is [semver](https://semver.org), three numbers: before 1.0, the middle one for new behaviour and the last for a fix. CI refuses to release anything else.

The release certificate is self-signed and lives in the repository's secrets. It must stay the same from release to release: Accessibility is granted to it, and a release signed with another would make everyone grant it again. The same holds for `SPARKLE_ED_KEY`, the private key that signs the update feed, without which a push to `main` fails: the app accepts only updates signed with the key whose public half it carries, so a release signed with another key would never reach anyone.

## Commits

[Conventional Commits](https://www.conventionalcommits.org): `type(scope): summary`, imperative and lowercase, at most 72 characters, with a short body that says what changed and why. The types are `feat`, `fix`, `tune` (a shipped value chosen again, such as a threshold), `refactor`, `perf`, `test`, `build` and `docs`. The scope names the part that changed, such as `recognition`, `actions`, `settings` or `general-page`.
