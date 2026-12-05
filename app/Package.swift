// swift-tools-version:5.9
// The Xcode project comes later (CLAUDE.md section 8). Until then this package
// builds the same sources with the Command Line Tools, and scripts/bundle.sh
// wraps the binary in a real ShipToScroll.app so we can run and test it.
//
// Everything lives in the ShipToScrollKit library rather than in the
// executable, so that VaultEngine and friends can be unit tested and so dev
// tools (MarkSheet) can draw the same views the app does.
import PackageDescription

let package = Package(
    name: "ShipToScroll",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "ShipToScrollKit",
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "ShipToScroll",
            dependencies: ["ShipToScrollKit"]
        ),
        // Dev only: renders the brand marks to a PNG so they can be checked
        // without running the app. Never shipped.
        .executableTarget(
            name: "MarkSheet",
            dependencies: ["ShipToScrollKit"]
        ),
        .testTarget(
            name: "ShipToScrollKitTests",
            dependencies: ["ShipToScrollKit"]
        ),
    ]
)
