// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be scored without a trackpad, a window or a display. The app itself
/// is an Xcode target (see `project.yml`): SwiftPM has no `.app` product.
/// `Frames` is shared; the source, the engine and the recordings never depend on one another.
/// Nothing under `Tools/` is a product, so the app cannot reach a recording.
let package = Package(
    name: "Engine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Frames", targets: ["Frames"]),
        .library(name: "ContactSource", targets: ["ContactSource"]),
        .library(name: "Recogniser", targets: ["Recogniser"]),
        .library(name: "Mappings", targets: ["Mappings"]),
        .library(name: "Clocks", targets: ["Clocks"]),
        .library(name: "Logging", targets: ["Logging"]),
    ],
    targets: [
        .target(name: "Frames"),
        .testTarget(name: "FramesTests", dependencies: ["Frames"]),

        .target(name: "ContactSource", dependencies: ["Frames"]),
        .testTarget(
            name: "ContactSourceTests",
            dependencies: ["ContactSource", "Frames"]
        ),

        .target(name: "Recogniser", dependencies: ["Frames"]),
        .testTarget(
            name: "RecogniserTests",
            dependencies: ["Recogniser", "Frames", "Recordings", "Scoring", "Mappings"]
        ),

        // Out of `App/` because what a timer gets wrong is invisible on screen.
        .target(name: "Clocks", dependencies: ["ContactSource", "Recogniser"]),
        .testTarget(name: "ClocksTests", dependencies: ["Clocks"]),

        // Out of `App/`: what it decides (drop an unchanged frame, forget what a departure
        // invalidated) fails by writing more, which no reader of a log would notice.
        .target(name: "Logging", dependencies: ["ContactSource", "Recogniser", "Frames"]),
        .testTarget(name: "LoggingTests", dependencies: ["Logging", "ContactSource", "Recogniser", "Frames"]),

        // Depends on nothing: what is offered is a decision about the product, not about the glass.
        .target(name: "Mappings"),
        .testTarget(name: "MappingsTests", dependencies: ["Mappings"]),

        .target(name: "Recordings", dependencies: ["Frames"], path: "Tools/Recordings", resources: [.copy("Resources")]),
        .testTarget(name: "RecordingsTests", dependencies: ["Recordings", "Frames"]),

        // One implementation, used by the suite and by the instrument alike.
        .target(name: "Scoring", dependencies: ["Recordings", "Recogniser", "Frames", "Mappings"], path: "Tools/Scoring"),
        .testTarget(name: "ScoringTests", dependencies: ["Scoring", "Recogniser", "Frames"]),

        // Reads the trackpad through `ContactSource`, the path the product reads it through, so
        // the evidence has one dialect rather than two.
        .executableTarget(
            name: "Instrument",
            dependencies: ["Recordings", "Scoring", "ContactSource", "Recogniser", "Frames"],
            path: "Tools/Instrument"
        ),
    ]
)
