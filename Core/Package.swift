// swift-tools-version:6.0
// The app's logic, kept apart from the screens so it can be tested on its own (swift test).
// The Xcode project compiles these same files straight into the app.
import PackageDescription

let package = Package(
    name: "WhereCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "WhereCore", targets: ["WhereCore"])],
    targets: [
        .target(name: "WhereCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "WhereCoreTests", dependencies: ["WhereCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
