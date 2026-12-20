// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "FileDeck",
    platforms: [.macOS("15.0")],
    targets: [
        .executableTarget(name: "FileDeck"),
        .testTarget(name: "FileDeckTests", dependencies: ["FileDeck"])
    ]
)
