// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Macoffee",
    platforms: [.macOS(.v12)],
    targets: [
        .target(name: "MacoffeeKit"),
        .executableTarget(name: "Macoffee", dependencies: ["MacoffeeKit"]),
        .testTarget(name: "MacoffeeKitTests", dependencies: ["MacoffeeKit"]),
    ]
)
