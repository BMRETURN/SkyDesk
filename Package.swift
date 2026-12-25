// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SkyDesk",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SkyDesk", targets: ["SkyDesk"])
    ],
    targets: [
        .executableTarget(
            name: "SkyDesk",
            path: "Sources/SkyDesk",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
