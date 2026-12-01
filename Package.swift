// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Hibi",
    platforms: [.macOS(.v14)],
    dependencies: [
        // On-device Whisper speech recognition (Core ML / Neural Engine).
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "1.1.1"),
    ],
    targets: [
        .executableTarget(
            name: "Hibi",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit"),
            ],
            path: "Sources/Hibi",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("LocalAuthentication"),
            ]
        ),
        .testTarget(name: "HibiTests", dependencies: ["Hibi"], path: "Tests/HibiTests"),
    ]
)
