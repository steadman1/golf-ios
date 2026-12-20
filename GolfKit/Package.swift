// swift-tools-version: 6.0
import PackageDescription

// The GolfKit module graph (DESIGN §5.1). Arrows point down only — a lower
// target never imports a higher one:
//
//   GolfFeatures → GolfTable → GolfDesign → GolfAPI → GolfCore
//   GolfEngine → GolfAPI
//
// GolfCore and GolfAPI compile for macOS so `swift test` runs anywhere;
// GolfEngine is the iOS/simulator-only exception once the CPython shim
// lands (M0 spike; GolfEngine proper is M7).
let scaffoldSettings: [SwiftSetting] = [
    // Swift 6 language mode, strict concurrency `complete` (DESIGN §14.1).
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("StrictConcurrency"),
]

let package = Package(
    name: "GolfKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "GolfCore", targets: ["GolfCore"]),
        .library(name: "GolfAPI", targets: ["GolfAPI"]),
        .library(name: "GolfEngine", targets: ["GolfEngine"]),
        .library(name: "GolfDesign", targets: ["GolfDesign"]),
        .library(name: "GolfTable", targets: ["GolfTable"]),
        .library(name: "GolfFeatures", targets: ["GolfFeatures"]),
    ],
    targets: [
        .target(name: "GolfCore", swiftSettings: scaffoldSettings),
        .target(
            name: "GolfAPI",
            dependencies: ["GolfCore"],
            swiftSettings: scaffoldSettings
        ),
        .target(
            name: "GolfEngine",
            dependencies: ["GolfAPI"],
            // `Resources/engine-bundle.json` — the offline engine bundle
            // GolfBot's tools/ios/bundle_engine.py stamps from the pinned web
            // source (DESIGN §6.7; M0 CPython spike): offline_table.py's exact
            // import closure plus RULES.md, versioned by a sha256 of the file
            // set, baked into the app instead of fetched (D14, guideline
            // 2.5.2). The spike copy lives here; the real GolfEngine target
            // (M7) consumes it the same way.
            resources: [.process("Resources/engine-bundle.json")],
            swiftSettings: scaffoldSettings
        ),
        .target(
            name: "GolfDesign",
            dependencies: ["GolfAPI"],
            // `Resources/icons.json` — the icon resource gen_icons.py
            // generates from the web's icons.js (DESIGN §16.2; B §9.1).
            // `Fonts/SeuratProB-Regular.otf` — the Seurat face registered at
            // launch (B §3.1, §3.6; O1: Debug/internal only until licensed).
            // The font rule names the file, not the directory: a directory-level
            // `.process("Fonts")` would exclude the Fonts/*.swift sources from
            // compilation (verified on this toolchain).
            resources: [.process("Resources"), .process("Fonts/SeuratProB-Regular.otf")],
            swiftSettings: scaffoldSettings
        ),
        .target(
            name: "GolfTable",
            dependencies: ["GolfDesign"],
            swiftSettings: scaffoldSettings
        ),
        .target(
            name: "GolfFeatures",
            dependencies: ["GolfTable"],
            swiftSettings: scaffoldSettings
        ),
        .testTarget(
            name: "GolfCoreTests",
            dependencies: ["GolfCore"],
            swiftSettings: scaffoldSettings
        ),
        .testTarget(
            name: "GolfEngineTests",
            dependencies: ["GolfEngine"],
            swiftSettings: scaffoldSettings
        ),
        .testTarget(
            name: "GolfDesignTests",
            dependencies: ["GolfDesign"],
            swiftSettings: scaffoldSettings
        ),
    ]
)
