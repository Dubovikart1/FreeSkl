// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FreeSklCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "FreeSklCore", targets: ["FreeSklCore"])],
    targets: [
        .target(name: "FreeSklCore"),
        .testTarget(
            name: "FreeSklCoreTests",
            dependencies: ["FreeSklCore"],
            resources: [.process("Fixtures")]
        ),
    ]
)
