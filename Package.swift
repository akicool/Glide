// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Glide",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CMultitouch"),
        .target(name: "GestureCore"),
        .executableTarget(name: "Glide", dependencies: ["CMultitouch", "GestureCore"]),
        .testTarget(name: "GestureCoreTests", dependencies: ["GestureCore"]),
    ]
)
