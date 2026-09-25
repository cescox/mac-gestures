# Gestures

Gestures turns a tap or a swipe on your Mac's trackpad into an action you chose. Tap with three, four or five fingers, once, twice or three times, or swipe with them left, right, up or down, and it runs whatever you assigned to that gesture: any keyboard shortcut, a single key or modifier on its own, a media key, a middle click, one of your Shortcuts, an app, or a web address.

It sits in the menu bar with no Dock icon, and it is set up in one window shaped like System Settings. Nothing is bound on a fresh install; a resting palm or a parked thumb is never a tap. Built-in trackpad or Magic Trackpad, macOS 14 or later.

**Not yet released.** Everything above works; there is no download yet.

## One permission, and nothing leaves your Mac

Gestures asks for Accessibility (called Device Control and Data Access from macOS 27), the permission any app needs to send a keystroke, and for nothing else. It reads the trackpad through the public touch API inside the App Sandbox, with no Input Monitoring, no private framework, no kernel extension and no background helper. It has no network code, no account and no server.

## Building

Requires macOS 14 or later and Xcode. The app also needs XcodeGen: `brew install xcodegen`.

```sh
swift test               # the engine: no Xcode, no window, no trackpad needed
./scripts/build.sh       # the app: generates the project, builds it, checks the sandbox and the signature
./scripts/build.sh --run # the same, then launches it and streams what it reports
```

The app's own tests run through Xcode once the build script has generated the project:

```sh
xcodebuild test -project App.xcodeproj -scheme App -destination 'platform=macOS' -only-testing:AppTests
```

Dropping `-only-testing:AppTests` adds the UI suite, which drives the real window and owns the cursor and keyboard for as long as it runs. Start it when you are stepping away from the machine.

## Layout

- **`Sources/`** is the engine, a Swift package. `Recognition` turns touch samples into taps and gestures and imports only Foundation; `Trackpads` is everything that touches macOS to read a touch; `Clocks` is the timer `Trackpads` and the app run on, while the engine is only ever handed the time; `Recordings` writes the raw touch stream to disk in debug builds, so a gesture that went wrong can be read back afterwards. It builds and scores with `swift test` alone, against the recorded sessions in `Tests/RecognitionTests/Recordings/`.
- **`App/`** is the Xcode target. `project.yml` is the source of truth; `App.xcodeproj` is generated from it by the build script and never committed. `AppTests/Unit` checks what `App/` computes without launching anything; `AppTests/UI` drives the built app.
