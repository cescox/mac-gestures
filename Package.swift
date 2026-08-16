// swift-tools-version: 6.0
import PackageDescription

/// The modules that can be scored without a trackpad, a window or a display. The app itself
/// is an Xcode target (see `project.yml`): SwiftPM has no `.app` product.
/// Nothing under `Tools/` is a product, so the app cannot reach a recording.
let package = Package(
    name: "Engine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Frames", targets: ["Frames"]),
        .library(name: "ContactSource", targets: ["ContactSource"]),
    ],
    targets: [
        .target(name: "Frames"),
        .testTarget(name: "FramesTests", dependencies: ["Frames"]),

        .target(name: "ContactSource", dependencies: ["Frames"]),
        .testTarget(
            name: "ContactSourceTests",
            dependencies: ["ContactSource", "Frames"]
        ),

        .target(name: "Recordings", dependencies: ["Frames"], path: "Tools/Recordings", resources: [.copy("Resources")]),
        .testTarget(name: "RecordingsTests", dependencies: ["Recordings", "Frames"]),
    ]
)
