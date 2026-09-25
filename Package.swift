// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be tested without a trackpad or a display. The app itself is an Xcode
/// target (see `project.yml`): SwiftPM has no `.app` product.
/// `Trackpads` and the app take a clock; `Recognition` is handed instants, so it imports nothing.
/// `Recordings` is debug scaffolding but still a product: the app can depend on nothing else.
let package = Package(
    name: "Engine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Clocks", targets: ["Clocks"]),
        .library(name: "Recognition", targets: ["Recognition"]),
        .library(name: "Trackpads", targets: ["Trackpads"]),
        .library(name: "Recordings", targets: ["Recordings"]),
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

        // Everything that touches macOS to read a touch: the event taps, the monitor feeding the
        // engine, and the IOKit registry of attached trackpads, matched in this one place.
        .target(name: "Trackpads", dependencies: ["Clocks", "Recognition"]),
        .testTarget(name: "TrackpadsTests", dependencies: ["Trackpads", "Clocks", "Recognition"]),

        // The raw touch stream kept on disk for a retention period. It imports AppKit, so
        // `RecognitionTests` may not import it, or a sensor change could silently move the tallies;
        // the file is read on both sides of that fence.
        .target(name: "Recordings", dependencies: ["Trackpads", "Recognition"]),
        .testTarget(
            name: "RecordingsTests",
            dependencies: ["Recordings", "Trackpads", "Recognition"]
        ),
    ]
)
