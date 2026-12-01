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
                "llama",
            ],
            path: "Sources/Hibi",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("LocalAuthentication"),
                // llama.framework is copied into Hibi.app/Contents/Frameworks by scripts/build.sh.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
        // llama.cpp, used to run EmbeddingGemma for "search by meaning".
        .binaryTarget(
            name: "llama",
            url: "https://github.com/ggml-org/llama.cpp/releases/download/b12894/llama-b12894-xcframework.zip",
            checksum: "376ab58d60eb5aeaedf0903bde28f310f0ce8b09de04443c831b2a6ddcd830c1"
        ),
        .testTarget(name: "HibiTests", dependencies: ["Hibi"], path: "Tests/HibiTests"),
    ]
)
