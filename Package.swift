// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be tested without a trackpad or a display. The app itself is an Xcode
/// target (see `project.yml`): SwiftPM has no `.app` product.
/// `Trackpads` imports `Recognition` and never the reverse, so the engine imports nothing and
/// cannot reach AppKit or IOKit. Only `Sources/` is a product.
let package = Package(
    name: "Engine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Clocks", targets: ["Clocks"]),
        .library(name: "Recognition", targets: ["Recognition"]),
        .library(name: "Trackpads", targets: ["Trackpads"]),
        .library(name: "Logging", targets: ["Logging"]),
    ],
    targets: [
        // The run loop's timer, and the seam that replaces it in tests.
        .target(name: "Clocks"),
        .testTarget(name: "ClocksTests", dependencies: ["Clocks"]),

        // Samples in, taps and gestures out. It has no clock or run loop; a recording replays
        // through the one call the live stream uses.
        .target(name: "Recognition"),
        .testTarget(
            name: "RecognitionTests",
            dependencies: ["Recognition"],
            resources: [.copy("Recordings")]
        ),

        // Everything that touches macOS to read a touch: the event tap, contact numbering, and the
        // monitor feeding the engine. Permission and the on/off switch are the app's.
        .target(name: "Trackpads", dependencies: ["Clocks", "Recognition"]),
        .testTarget(name: "TrackpadsTests", dependencies: ["Trackpads", "Clocks", "Recognition"]),

        // A target of its own: what it decides (drop an event whose touches have not changed,
        // forget a trackpad when its number is dropped) is not something a log reader could check.
        .target(name: "Logging", dependencies: ["Trackpads", "Recognition"]),
        .testTarget(
            name: "LoggingTests",
            dependencies: ["Logging", "Trackpads", "Recognition"]
        ),
    ]
)
