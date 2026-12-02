// swift-tools-version:5.9
// The Xcode project comes later (CLAUDE.md section 8). Until then this package
// builds the same sources with the Command Line Tools, and scripts/bundle.sh
// wraps the binary in a real ShipToScroll.app so we can run and test it.
import PackageDescription

let package = Package(
    name: "ShipToScroll",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ShipToScroll",
            resources: [.process("Resources")]
        )
    ]
)
