// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be tested without a trackpad or a display. `Recognition` imports nothing.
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

        // Trackpad events in, gesture events out. It has no clock, so a recording replays
        // through the same call the live stream uses.
        .target(name: "Recognition"),
        .testTarget(
            name: "RecognitionTests",
            dependencies: ["Recognition", "Recordings"],
            // The corpus is read where it sits in the source tree, never from the bundle.
            exclude: ["Corpus/Recordings"]
        ),

        // Everything that touches macOS to read a touch: the event taps, the monitor feeding the
        // engine, and the IOKit registry of attached trackpads, matched in this one place.
        .target(name: "Trackpads", dependencies: ["Clocks", "Recognition"]),
        .testTarget(name: "TrackpadsTests", dependencies: ["Trackpads", "Clocks", "Recognition"]),

        // The raw touch stream kept on disk for a retention period, and read back for scoring.
        // Debug scaffolding: the app builds it only under `#if DEBUG`.
        .target(name: "Recordings", dependencies: ["Recognition"]),
        .testTarget(
            name: "RecordingsTests",
            dependencies: ["Recordings", "Recognition"]
        ),
    ]
)
