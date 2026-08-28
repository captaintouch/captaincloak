// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CaptainCloakDemo",
    platforms: [
        .macOS(.v13),
        .iOS(.v16)
    ],
    dependencies: [
        .package(path: "../library")
    ],
    targets: [
        .executableTarget(
            name: "CaptainCloakDemo",
            dependencies: [
                .product(name: "CaptainCloak", package: "CaptainCloak")
            ]
        ),
        .executableTarget(
            name: "CaptainCloakDemoiOS",
            dependencies: [
                .product(name: "CaptainCloak", package: "CaptainCloak")
            ]
        )
    ]
)
