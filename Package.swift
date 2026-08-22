// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be scored without a trackpad, a window or a display. The app itself
/// is an Xcode target (see `project.yml`): SwiftPM has no `.app` product.
/// `Frames` is shared; the source, the engine and the recordings never depend on one another.
/// Only `Sources/` is a product, so the app cannot reach a recording or a hand-authored frame.
let package = Package(
    name: "Engine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Frames", targets: ["Frames"]),
        .library(name: "TrackpadSensor", targets: ["TrackpadSensor"]),
        .library(name: "Recogniser", targets: ["Recogniser"]),
        .library(name: "TrackpadMonitor", targets: ["TrackpadMonitor"]),
        .library(name: "Mappings", targets: ["Mappings"]),
        .library(name: "Clocks", targets: ["Clocks"]),
        .library(name: "Logging", targets: ["Logging"]),
    ],
    targets: [
        // The vocabulary, notices included: every module that words or acts on one would otherwise
        // depend on the sensor to name it.
        .target(name: "Frames"),
        .testTarget(name: "FramesTests", dependencies: ["Frames"]),

        // Frames written by hand, for suites that state a rule rather than replay a recording. One
        // target, so a pad size or tap duration cannot mean two things in two suites unnoticed.
        .target(name: "Authoring", dependencies: ["Frames"], path: "Tests/Authoring"),

        .target(name: "TrackpadSensor", dependencies: ["Frames"]),
        .testTarget(
            name: "TrackpadSensorTests",
            dependencies: ["TrackpadSensor", "Frames"]
        ),

        .target(name: "Recogniser", dependencies: ["Frames"]),
        .testTarget(
            name: "RecogniserTests",
            dependencies: ["Recogniser", "Frames", "Authoring", "Recordings", "Scoring", "Mappings"]
        ),

        // The live pairing of a `TrackpadSensor`'s stream and the recognition engine.
        .target(name: "TrackpadMonitor", dependencies: ["Frames", "Recogniser"]),
        .testTarget(
            name: "TrackpadMonitorTests",
            dependencies: ["TrackpadMonitor", "Frames", "Authoring", "Recogniser", "Scoring"]
        ),

        // Out of `App/` because what a timer gets wrong is invisible on screen.
        .target(name: "Clocks", dependencies: ["TrackpadSensor", "TrackpadMonitor"]),
        .testTarget(name: "ClocksTests", dependencies: ["Clocks"]),

        // Out of `App/`: what it decides (drop an unchanged frame, forget what a departure
        // invalidated) fails by writing more, which no reader of a log would notice.
        .target(name: "Logging", dependencies: ["TrackpadSensor", "Recogniser", "Frames"]),
        .testTarget(
            name: "LoggingTests",
            dependencies: ["Logging", "TrackpadSensor", "Recogniser", "Frames", "Authoring"]
        ),

        // Depends on nothing: what is offered is a decision about the product, not about the glass.
        .target(name: "Mappings"),
        .testTarget(name: "MappingsTests", dependencies: ["Mappings"]),

        .target(name: "Recordings", dependencies: ["Frames"], path: "Tools/Recordings", resources: [.copy("Resources")]),
        .testTarget(name: "RecordingsTests", dependencies: ["Recordings", "Frames", "Authoring"]),

        // One implementation, used by the suite and by the instrument alike.
        .target(name: "Scoring", dependencies: ["Recordings", "Recogniser", "Frames", "Mappings"], path: "Tools/Scoring"),
        .testTarget(name: "ScoringTests", dependencies: ["Scoring", "Recogniser", "Frames"]),

        // Reads the trackpad through `TrackpadSensor`, the path the product reads it through, so
        // the evidence has one dialect rather than two.
        .executableTarget(
            name: "Instrument",
            dependencies: ["Recordings", "Scoring", "TrackpadSensor", "Recogniser", "Frames"],
            path: "Tools/Instrument"
        ),
    ]
)
