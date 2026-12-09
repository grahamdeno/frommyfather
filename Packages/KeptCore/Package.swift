// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeptCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "KeptCore", targets: ["KeptCore"])
    ],
    targets: [
        .target(name: "KeptCore"),
        .testTarget(name: "KeptCoreTests", dependencies: ["KeptCore"])
    ]
)
