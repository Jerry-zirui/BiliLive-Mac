// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BiliLive",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "BiliLive", targets: ["BiliLive"])
    ],
    targets: [
        .executableTarget(
            name: "BiliLive",
            path: "Sources/BiliLive",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
