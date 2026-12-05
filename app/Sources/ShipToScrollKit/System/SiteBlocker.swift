import Foundation
import AppKit

/// Keeps blocked sites off the screen while the vault is empty
/// (CLAUDE.md section 4.3).
///
/// Two jobs, at two speeds:
///
/// - **Redirect:** any blocked tab is sent to our lock page.
/// - **Sweep:** while locked we walk every tab of every window of every
///   supported browser, not just the frontmost one, which is what kills
///   background tabs and picture-in-picture video.
///
/// Browsers we cannot script (Firefox) are handled as blocked apps instead,
/// because we have no way to see or steer their tabs.
public final class SiteBlocker {

    public static let lockPage = "https://shiptoscroll.com/locked"

    private let browsers: BrowserMonitor
    private let distractions: () -> RuleList

    public init(browsers: BrowserMonitor, distractions: @escaping () -> RuleList) {
        self.browsers = browsers
        self.distractions = distractions
    }

    /// Where a blocked domain gets sent. The site is passed through so the
    /// page can say which one it was (CLAUDE.md section 5.4).
    public static func lockURL(for domain: String) -> String {
        var components = URLComponents(string: lockPage)!
        components.queryItems = [URLQueryItem(name: "site", value: domain)]
        return components.url?.absoluteString ?? lockPage
    }

    /// The whole sweep: every tab everywhere, redirected if blocked.
    /// Called on a timer while the vault is empty.
    public func sweep() {
        let list = distractions()
        guard !list.isEmpty else { return }

        for tab in browsers.allTabs() {
            guard let target = list.match(url: tab.url) else { continue }
            guard case .site(let domain, _, _) = target else { continue }
            // Already on the lock page: leave it alone, or we would reload
            // it every few seconds.
            guard !tab.url.hasPrefix(Self.lockPage) else { continue }
            browsers.redirect(tab, to: Self.lockURL(for: domain))
        }

        // Private windows hide their tabs from us, so while locked they have
        // to go (CLAUDE.md section 4.3).
        for browser in SupportedBrowser.allCases where browser.isRunning {
            browsers.closePrivateWindows(of: browser)
        }
    }

    /// Is a blocked site visible right now?
    ///
    /// "Visible" means the active tab of any window that is not minimised,
    /// across every browser, so a blocked site parked on a second monitor
    /// still drains the vault (CLAUDE.md section 3.1).
    public func visibleDistraction() -> String? {
        let list = distractions()
        guard !list.isEmpty else { return nil }
        for tab in browsers.visibleTabs() {
            guard !tab.url.hasPrefix(Self.lockPage) else { continue }
            if let target = list.match(url: tab.url) { return target.name }
        }
        return nil
    }

    /// Is a blocked *app* frontmost? The other half of the drain rule.
    public func frontmostDistractionApp() -> String? {
        guard let front = NSWorkspace.shared.frontmostApplication,
              let id = front.bundleIdentifier,
              let target = distractions().match(bundleID: id)
        else { return nil }
        return target.name
    }
}
