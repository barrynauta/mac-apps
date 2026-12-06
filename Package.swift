// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PosturePal",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PosturePal", path: "Sources/PosturePal")
    ]
)
