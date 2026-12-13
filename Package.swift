// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpiumwareUI",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "OpiumwareUI", targets: ["OpiumwareUI"])
    ],
    targets: [
        .executableTarget(
            name: "OpiumwareUI",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedLibrary("z")
            ]
        )
    ]
)
