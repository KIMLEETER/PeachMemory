// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PeachMemory",
    platforms: [
        .macOS(.v13),
        .iOS(.v17)
    ],
    products: [
        .executable(
            name: "PeachMemory",
            targets: ["PeachMemory"]
        )
    ],
    targets: [
        .executableTarget(
            name: "PeachMemory"
        ),
        .testTarget(
            name: "PeachMemoryTests",
            dependencies: ["PeachMemory"]
        )
    ]
)
