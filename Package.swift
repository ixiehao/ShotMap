// swift-tools-version: 5.9
import PackageDescription
import Foundation

// Optional local integration. An ordinary ShotMap checkout has no dependency
// on the player project or any remote package.
let playerPath = ProcessInfo.processInfo.environment["SHOTMAP_NEXTFRAMEPLAYER_PATH"].flatMap { $0.isEmpty ? nil : $0 }
let playerDependencies: [Package.Dependency] = playerPath.map { [.package(path: $0)] } ?? []
let playerTargets: [Target.Dependency] = playerPath.map {
    [.product(name: "NextFramePlayerKit", package: URL(fileURLWithPath: $0).standardizedFileURL.lastPathComponent)]
} ?? []

let compatibilitySettings: [SwiftSetting] = playerPath != nil && ProcessInfo.processInfo.environment["NFP_ENABLE_LIBMPV"] == "1"
    ? [.define("NFP_LIBMPV_COMPATIBILITY")] : []

let package = Package(
    name: "ShotMap",
    defaultLocalization: "en",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "ShotMap", targets: ["ShotMapApp"])
    ],
    dependencies: playerDependencies,
    targets: [
        .target(name: "MediaPlayback", path: "Vendor/MediaPlayback/Sources"),
        .target(
            name: "CWebP",
            path: "Sources/CWebP",
            exclude: ["COPYING", "PATENTS"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath(".")]
        ),
        .executableTarget(
            name: "ShotMapApp",
            dependencies: ["CWebP", "MediaPlayback"] + playerTargets,
            path: "Sources/ShotMapApp",
            resources: [.process("Resources")],
            swiftSettings: compatibilitySettings
        ),
        .testTarget(
            name: "ShotMapCoreTests",
            dependencies: ["ShotMapApp"],
            path: "Tests/ShotMapCoreTests",
            swiftSettings: compatibilitySettings
        )
    ]
)
