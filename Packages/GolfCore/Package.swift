// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "GolfCore",
    platforms: [
        // Provisional floor; the roadmap requires choosing the real deployment
        // target against the actual test phones before the app target exists.
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "GolfCore", targets: ["GolfCore"]),
    ],
    targets: [
        .target(name: "GolfCore"),
        .testTarget(
            name: "GolfCoreTests",
            dependencies: ["GolfCore"],
            resources: [
                .copy("Fixtures"),
            ]
        ),
    ]
)