// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CaptainCloak",
    platforms: [
        .iOS(.v13),
        .macOS(.v11)
    ],
    products: [
        .library(name: "CaptainCloak", targets: ["CaptainCloak"])
    ],
    targets: [
        .target(name: "CaptainCloak"),
        .testTarget(name: "CaptainCloakTests", dependencies: ["CaptainCloak"])
    ]
)
