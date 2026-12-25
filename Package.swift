// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Island",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "Island", targets: ["Island"])],
    targets: [
        .executableTarget(name: "Island"),
        .testTarget(name: "IslandTests", dependencies: ["Island"]),
    ]
)
