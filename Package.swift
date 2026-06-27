// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PulseChatKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "PulseChatKit", targets: ["PulseChatKit"]),
    ],
    targets: [
        .target(name: "PulseChatKit"),
        .testTarget(name: "PulseChatKitTests", dependencies: ["PulseChatKit"]),
    ]
)
