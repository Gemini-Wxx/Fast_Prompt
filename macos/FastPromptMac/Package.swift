// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FastPromptMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "FastPromptMac", targets: ["FastPromptMac"])
    ],
    targets: [
        .executableTarget(
            name: "FastPromptMac",
            linkerSettings: [
                .linkedFramework("ServiceManagement"),
                .linkedFramework("WebKit"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "FastPromptMacTests",
            dependencies: ["FastPromptMac"]
        )
    ]
)
