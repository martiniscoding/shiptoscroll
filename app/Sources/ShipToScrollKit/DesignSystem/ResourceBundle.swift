import Foundation

extension Bundle {
    /// Where the lamb PNGs, the app icon and the fonts live.
    ///
    /// The same sources are built two ways: by SwiftPM, which puts resources
    /// in a generated bundle reachable as `Bundle.module`, and by the Xcode
    /// project, which copies them into the app bundle itself. `Bundle.module`
    /// does not even exist in the Xcode build, so the choice has to be made
    /// at compile time. SwiftPM defines `SWIFT_PACKAGE` for us.
    static var resources: Bundle {
        #if SWIFT_PACKAGE
        return .module
        #else
        return .main
        #endif
    }
}
