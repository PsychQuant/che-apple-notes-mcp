// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CheAppleNotesMCP",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        .package(url: "https://github.com/PsychQuant/che-mcp-kit-swift.git", .upToNextMinor(from: "0.3.0"))
    ],
    targets: [
        .executableTarget(
            name: "CheAppleNotesMCP",
            dependencies: [
                .product(name: "CheMCPKit", package: "che-mcp-kit-swift")
            ],
            path: "Sources/CheAppleNotesMCP",
            exclude: ["Info.plist", "Entitlements.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/CheAppleNotesMCP/Info.plist"
                ])
            ]
        ),
        .testTarget(
            name: "CheAppleNotesMCPTests",
            dependencies: ["CheAppleNotesMCP"],
            path: "Tests/CheAppleNotesMCPTests"
        ),
        .testTarget(
            name: "CheAppleNotesMCPE2ETests",
            dependencies: ["CheAppleNotesMCP"],
            path: "Tests/CheAppleNotesMCPE2ETests"
        )
    ]
)
