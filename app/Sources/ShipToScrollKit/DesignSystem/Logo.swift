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

// MARK: - Logos for things on the two lists

extension BrandMark {
    /// The mark for a site we have drawn, or nil for one we have not.
    ///
    /// Matched the way the rule list itself matches: the domain and its
    /// subdomains, so `m.youtube.com` gets YouTube's mark too.
    static func forSite(domain: String) -> BrandMark? {
        let host = domain.lowercased()
        return known.first { host == $0.domain || host.hasSuffix("." + $0.domain) }?.mark
    }

    /// Every site we have a mark for. One table, so Settings and onboarding
    /// cannot drift apart on what X or LeetCode looks like.
    private static let known: [(domain: String, mark: BrandMark)] = [
        ("x.com", .x),
        ("twitter.com", .x),
        ("youtube.com", .youtube),
        ("youtu.be", .youtube),
        ("instagram.com", .instagram),
        ("reddit.com", .reddit),
        ("linkedin.com", .linkedin),
        ("facebook.com", .facebook),
        ("netflix.com", .netflix),
        ("twitch.tv", .twitch),
        ("news.ycombinator.com", .hackerNews),
        ("leetcode.com", .leetcode),
        ("codeforces.com", .codeforces),
        ("hackerrank.com", .hackerrank),
    ]
}

/// The icon beside anything on the productive or distractions list.
///
/// Three cases, in order of how much we know: an app the user has installed
/// shows its real icon off disk; a site we have drawn shows our mark; and
/// anything else — an app that is not installed, a domain the user typed —
/// falls back to a plain symbol rather than to some other brand's logo.
struct TargetIcon: View {
    let target: Target
    var size: CGFloat = 20

    var body: some View {
        switch target {
        case .app(let bundleID, _):
            if let icon = AppIcons.icon(forAnyOf: [bundleID]) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size, height: size)
            } else {
                symbol("app")
            }

        case .site(let domain, _, _):
            if let mark = BrandMark.forSite(domain: domain) {
                BrandMarkView(mark: mark, size: size)
            } else {
                symbol("globe")
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.7))
            .foregroundStyle(Token.muted)
            .frame(width: size, height: size)
    }
}
