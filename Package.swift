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
            dependencies: ["Recogniser", "Frames", "Recordings", "Scoring"]
        ),

        .target(name: "Recordings", dependencies: ["Frames"], path: "Tools/Recordings", resources: [.copy("Resources")]),
        .testTarget(name: "RecordingsTests", dependencies: ["Recordings", "Frames"]),

        // One implementation, used by the suite and by the instrument alike.
        .target(name: "Scoring", dependencies: ["Recordings", "Recogniser", "Frames"], path: "Tools/Scoring"),

        // Reads the trackpad through `ContactSource`, the path the product reads it through, so
        // the evidence has one dialect rather than two.
        .executableTarget(
            name: "Instrument",
            dependencies: ["Recordings", "Scoring", "ContactSource", "Recogniser", "Frames"],
            path: "Tools/Instrument"
        ),
    ]
)
