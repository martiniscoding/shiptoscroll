import SwiftUI
import AppKit

/// What to show beside a name in the onboarding lists.
///
/// Websites only ever have a drawn mark. Things that are Mac apps prefer the
/// real icon off the user's disk, which is always right and always current,
/// and fall back to our drawn mark when the app isn't installed.
enum Logo: Hashable {
    case mark(BrandMark)
    case app(bundleIDs: [String], fallback: BrandMark)

    static func app(_ bundleIDs: String..., fallback: BrandMark) -> Logo {
        .app(bundleIDs: bundleIDs, fallback: fallback)
    }
}

/// Looks up an installed app's icon by bundle ID.
///
/// `urlForApplication(withBundleIdentifier:)` asks Launch Services where an
/// app lives; `icon(forFile:)` then hands back its real icon. Neither needs a
/// permission, and both are cheap, but the answers are cached anyway since
/// onboarding draws the same handful of icons on every redraw.
enum AppIcons {
    private static var cache: [String: NSImage?] = [:]

    static func icon(forAnyOf bundleIDs: [String]) -> NSImage? {
        for id in bundleIDs {
            if let cached = cache[id] {
                if let image = cached { return image }
                continue
            }
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            let image = url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            cache[id] = image
            if let image { return image }
        }
        return nil
    }
}

/// Draws a `Logo` at a given size.
struct LogoView: View {
    let logo: Logo
    var size: CGFloat = 20

    var body: some View {
        switch logo {
        case .mark(let mark):
            BrandMarkView(mark: mark, size: size)

        case .app(let bundleIDs, let fallback):
            if let icon = AppIcons.icon(forAnyOf: bundleIDs) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size, height: size)
            } else {
                BrandMarkView(mark: fallback, size: size)
            }
        }
    }
}
