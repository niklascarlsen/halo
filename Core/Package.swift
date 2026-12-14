// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "HaloCore",
    platforms: [.macOS(.v27)],
    products: [.library(name: "HaloCore", targets: ["HaloCore"])],
    targets: [
        // Pure, testable logic with no dependency on live window or accessibility state.
        .target(name: "HaloCore"),
        .testTarget(name: "HaloCoreTests", dependencies: ["HaloCore"]),
    ]
)
