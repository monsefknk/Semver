// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Semver",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.executable(name: "semver", targets: ["semver"]), .library(name: "SemverKit", targets: ["SemverKit"])],
    dependencies: [.package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0")],
    targets: [
        .target(name: "SemverKit"),
        .executableTarget(name: "semver", dependencies: ["SemverKit", .product(name: "ArgumentParser", package: "swift-argument-parser")]),
        .testTarget(name: "SemverKitTests", dependencies: ["SemverKit"]),
    ]
)
