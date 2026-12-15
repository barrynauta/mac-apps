// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PosturePal",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../shared/Pal")],
    targets: [
        .executableTarget(name: "PosturePal", dependencies: [.product(name: "Pal", package: "Pal")], path: "Sources/PosturePal")
    ]
)
