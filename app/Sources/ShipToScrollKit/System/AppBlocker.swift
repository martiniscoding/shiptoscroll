import Foundation
import AppKit

/// Closes distracting apps while the vault is empty (CLAUDE.md section 4.5).
///
/// Politely first: `terminate()` is the same request the Quit menu sends, so
/// the app gets to save. Only if it ignores that do we force it.
public final class AppBlocker {

    /// Apps we refuse to block, whatever the user puts on the list. Blocking
    /// Finder or System Settings would make the Mac unusable, and blocking
    /// ourselves would be funny once.
    public static let neverBlock: Set<String> = [
        "com.apple.finder",
        "com.apple.systempreferences",
        "com.apple.loginwindow",
        "com.apple.dock",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui",
        "com.apple.Spotlight",
        "com.apple.ActivityMonitor",
        Bundle.main.bundleIdentifier ?? "com.shiptoscroll.app",
    ]

    /// Called when we close something, so the menu bar can say "Meh. Locked."
    public var onBlocked: ((String) -> Void)?

    /// Bundle IDs we have already asked to quit, so a stubborn app gets
    /// forced on the next sweep rather than asked again forever.
    private var asked: Set<String> = []

    public init() {}

    /// True if this app may be blocked at all.
    public static func canBlock(bundleID: String) -> Bool {
        !neverBlock.contains(bundleID.lowercased()) && !neverBlock.contains(bundleID)
    }

    /// Closes every running app on the distractions list.
    public func enforce(distractions: RuleList) {
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  let id = app.bundleIdentifier,
                  Self.canBlock(bundleID: id),
                  let target = distractions.match(bundleID: id)
            else { continue }

            if asked.contains(id) {
                // It ignored the polite request last time.
                app.forceTerminate()
            } else {
                asked.insert(id)
                app.terminate()
            }
            onBlocked?(target.name)
        }
    }

    /// Forgets who has been asked, so the next lock starts politely again.
    public func reset() { asked.removeAll() }

    // MARK: Things the user should be warned about

    /// Apps the user earns with. Blocking your own terminal is allowed, but
    /// the lamb should raise an eyebrow first (CLAUDE.md section 4.5).
    public static func isEarningApp(bundleID: String, productive: RuleList) -> Bool {
        productive.match(bundleID: bundleID) != nil
    }

    /// "Meh. If you block Terminal, how will you push?"
    public static func warning(forBlocking name: String) -> String {
        "Meh. If you block \(name), how will you push?"
    }
}
