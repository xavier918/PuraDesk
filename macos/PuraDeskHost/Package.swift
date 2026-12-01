// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PuraDeskHost",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PuraDeskProtocol", targets: ["PuraDeskProtocol"]),
        .executable(name: "puradesk-host", targets: ["PuraDeskHost"])
    ],
    targets: [
        .target(name: "PuraDeskProtocol"),
        .executableTarget(name: "PuraDeskHost", dependencies: ["PuraDeskProtocol"]),
        .testTarget(name: "PuraDeskProtocolTests", dependencies: ["PuraDeskProtocol"])
    ]
)

