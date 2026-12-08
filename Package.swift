// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GeodeVersionSwitcher",
    platforms: [.iOS(.v15), .macOS(.v13)],
    products: [
        .library(name: "GVSCore", targets: ["GVSCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.19")
    ],
    targets: [
        .target(
            name: "GVSCore",
            dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")]
        ),
        .testTarget(name: "GVSCoreTests", dependencies: ["GVSCore"])
    ]
)
