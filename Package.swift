// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LevelsetCore",
    platforms: [.iOS(.v16)],
    products: [.library(name: "LevelsetCore", targets: ["LevelsetCore"])],
    targets: [
        .target(name: "LevelsetCore"),
        .testTarget(name: "LevelsetCoreTests", dependencies: ["LevelsetCore"])
    ]
)
