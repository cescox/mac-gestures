# Gestures

A macOS utility that turns deliberate taps on a trackpad into actions — tap three fingers, run the thing you mapped to it.

**Status: early. The app recognises gestures; nothing is mapped to an action yet.** Tap three fingers on a running build and a three-finger gesture is reported, to the status item and to the unified log. There is a settings window in the shape of System Settings, and every page in it is empty: there are no mappings yet, and nothing to bind one to.

## The hard problem

A tap is made of *some* of the contacts on the trackpad. A palm resting on the glass, a thumb parked at the edge, a finger that was already down — deciding which of them a person meant as one deliberate act is the whole difficulty, and it is why this is not a weekend project.

The failure that matters is a **false fire**: doing something nobody asked for. A missed tap costs a retap. A false fire costs trust.

## How it reads the trackpad

Through the public touch API and nothing else — a listen-only event tap, `NSEvent`, `allTouches()`. No private frameworks.

That keeps the permission at **Input Monitoring**, which is the tier a sandboxed App Store app can hold, and it is measured rather than assumed: contacts arrive inside the App Sandbox with `com.apple.security.app-sandbox` and no other entitlement.

The cost is that the hardware tells us less this way than a private framework would. There is no contact size, area or pressure, so a tap has to be recognised from timing and position alone.

## Building

Requires macOS 14 or later, and Xcode.

```sh
swift test               # the engine — no Xcode, no window, no trackpad needed
./scripts/build.sh       # the app — needs `brew install xcodegen`
./scripts/build.sh --run # build it, launch it, and stream what it reports
```

The app is an accessory: no Dock icon, and a status item that lists the attached trackpads, shows the last gesture recognised, opens the settings window and can quit it. A Dock icon appears only while that window is up. It asks for Input Monitoring on first launch, and reports what it sees to the unified log.

```sh
/usr/bin/log stream --predicate 'subsystem == "com.cescox.gestures"' --style compact
```

## Layout

The engine is a Swift package so it can be built and scored with no Xcode, no window and no trackpad — detection is meant to be measured against recorded sessions rather than argued about, and that only works if scoring needs nothing but a compiler.

The app is an Xcode target because SwiftPM has no `.app` product and the Mac App Store needs one. `project.yml` is the source of truth and the `.xcodeproj` is generated from it by `scripts/build.sh` — never committed, because a generated project bakes in the name of the directory it was generated in.
