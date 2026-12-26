// swift-tools-version: 6.1

import PackageDescription

// A consumer of the engine with every optional component enabled, the way a host enables them. `swift
// build` on the engine compiles its own traits, but xcodebuild has no flag for a package's traits, so CI
// builds this package for tvOS and iOS to keep the opt-in code compiling for the device SDKs.
let package = Package(
    name: "DaxEngineAllTraits",
    platforms: [
        .iOS("17.4"),
        .tvOS("17.4"),
        .macOS("14.4"),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "DaxEngineAllTraits", targets: ["DaxEngineAllTraits"]),
    ],
    dependencies: [
        .package(
            name: "DaxEngine",
            path: "../..",
            traits: ["TrueHDObjectAudio", "DTSXObjectAudio", "DualLayerDolbyVision", "DolbyVisionStillReshaping",
                     "DolbyVisionFelCurves", "BitstreamMediaClock"]
        ),
    ],
    targets: [
        .target(
            name: "DaxEngineAllTraits",
            dependencies: [.product(name: "DaxEngine", package: "DaxEngine")]
        ),
    ]
)
