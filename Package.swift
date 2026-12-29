// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Decamp",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DecampKit", targets: ["DecampKit"]),
        .library(name: "DecampUI", targets: ["DecampUI"]),
    ],
    targets: [
        .target(name: "DecampKit"),
        .target(name: "DecampUI", dependencies: ["DecampKit"]),
        .executableTarget(name: "Decamp", dependencies: ["DecampUI"]),
        // An app with ordinary windows, for the live tests to move around.
        .executableTarget(name: "TestWindows", path: "Tests/TestWindows"),
        .testTarget(name: "DecampTests", dependencies: ["DecampKit", "DecampUI", "TestWindows"]),
    ]
)
