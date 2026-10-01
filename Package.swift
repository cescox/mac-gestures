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

        // Samples in, taps and gestures out. It has no clock or run loop; a recording replays
        // through the one call the live stream uses.
        .target(name: "Recognition"),
        .testTarget(
            name: "RecognitionTests",
            dependencies: ["Recognition", "Recordings"],
            resources: [.copy("Recordings")]
        ),

        // Everything that touches macOS to read a touch: the event taps, the monitor feeding the
        // engine, and the IOKit registry of attached trackpads, matched in this one place.
        .target(name: "Trackpads", dependencies: ["Clocks", "Recognition"]),
        .testTarget(name: "TrackpadsTests", dependencies: ["Trackpads", "Clocks", "Recognition"]),

        // The raw touch stream kept on disk for a retention period, and read back for scoring. It
        // stands on `Recognition` alone.
        .target(name: "Recordings", dependencies: ["Recognition"]),
        .testTarget(
            name: "RecordingsTests",
            dependencies: ["Recordings", "Recognition"]
        ),
    ]
)
