// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StickyLearn",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "StickyLearn", targets: ["StickyLearn"])
    ],
    targets: [
        .executableTarget(name: "StickyLearn", path: "Sources/StickyLearn"),
        .testTarget(name: "StickyLearnTests", dependencies: ["StickyLearn"], path: "Tests/StickyLearnTests")
    ],
    swiftLanguageModes: [.v5]
)
