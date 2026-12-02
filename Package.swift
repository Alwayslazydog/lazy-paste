// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LazyPaste",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "LazyPasteCore",
            targets: ["LazyPasteCore"]
        ),
        .executable(
            name: "LazyPaste",
            targets: ["LazyPasteApp"]
        )
    ],
    targets: [
        .target(
            name: "LazyPasteCore",
            path: "Sources/LazyPasteCore",
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("AppKit"),
                .linkedFramework("ImageIO"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        ),
        .executableTarget(
            name: "LazyPasteApp",
            dependencies: ["LazyPasteCore"],
            path: "Sources/LazyPasteApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "LazyPasteCoreTests",
            dependencies: ["LazyPasteCore"],
            path: "Tests/LazyPasteCoreTests"
        )
    ]
)
