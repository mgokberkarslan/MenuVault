// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "MenuVault",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MenuVaultCore"),
        .executableTarget(name: "MenuVault", dependencies: ["MenuVaultCore"]),
        .testTarget(name: "MenuVaultCoreTests", dependencies: ["MenuVaultCore"], resources: [.copy("Fixtures")]),
    ]
)
