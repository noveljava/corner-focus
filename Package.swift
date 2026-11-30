// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CornerFocus",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "CornerFocus", dependencies: ["FocusCore"]),
        .target(name: "FocusCore"),
        .testTarget(name: "FocusCoreTests", dependencies: ["FocusCore"]),
        .testTarget(name: "CornerFocusTests", dependencies: ["CornerFocus"])
    ]
)
