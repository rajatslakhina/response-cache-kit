// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "ResponseCacheKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "ResponseCacheKit", targets: ["ResponseCacheKit"]),
        .executable(name: "ResponseCacheDemo", targets: ["ResponseCacheDemo"])
    ],
    targets: [
        .target(
            name: "ResponseCacheKit"
        ),
        .executableTarget(
            name: "ResponseCacheDemo",
            dependencies: ["ResponseCacheKit"]
        ),
        .testTarget(
            name: "ResponseCacheKitTests",
            dependencies: ["ResponseCacheKit"]
        )
    ]
)
