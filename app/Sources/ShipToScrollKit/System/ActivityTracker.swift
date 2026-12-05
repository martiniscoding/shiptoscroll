import Foundation
import AppKit

/// The earning tick (CLAUDE.md section 4.2).
///
/// Every `tickSeconds`, it asks one question: is something on the productive
/// list frontmost — either the frontmost app, or the active tab of the
/// frontmost browser? If yes it credits one slice; if no it credits nothing.
///
/// That is the whole mechanism. There is no idle detection, no input
/// monitoring, no per-visit cap and no thinking-time grace. The daily limit
/// in `VaultEngine` is the only backstop, and `Presence` keeps an unattended
/// Mac from earning.
public final class ActivityTracker {

    /// Called with the name of whatever earned, once per tick that earns.
    public var onEarn: ((String) -> Void)?

    private let browsers: BrowserMonitor
    private let presence: Presence
    private var timer: Timer?

    /// Read fresh on every tick so changes in Settings take effect at once.
    private let productive: () -> RuleList
    private let tickSeconds: () -> Int

    /// The two things the tick asks the system. Injected so the rule can be
    /// tested without putting a real Mac into a particular state; the app
    /// always passes the real ones.
    private let frontmostBundleID: () -> String?
    private let activeTabURL: (SupportedBrowser) -> String?

    public init(browsers: BrowserMonitor,
                presence: Presence,
                productive: @escaping () -> RuleList,
                tickSeconds: @escaping () -> Int,
                frontmostBundleID: (() -> String?)? = nil,
                activeTabURL: ((SupportedBrowser) -> String?)? = nil) {
        self.browsers = browsers
        self.presence = presence
        self.productive = productive
        self.tickSeconds = tickSeconds
        self.frontmostBundleID = frontmostBundleID
            ?? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
        self.activeTabURL = activeTabURL ?? { [browsers] in browsers.activeTabURL(of: $0) }
    }

    public func start() {
        stop()
        let interval = Double(max(1, tickSeconds()))
        // `tolerance` lets macOS coalesce our timer with others it is already
        // waking for, which matters for battery life in a menu bar app that
        // runs all day.
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = interval * 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Restarts the timer, for when the tick length changes in Settings.
    public func restart() { start() }

    /// One tick. Internal rather than private so tests can drive it by hand.
    func tick() {
        guard presence.isUserPresent else { return }
        guard let source = productiveSourceNow() else { return }
        onEarn?(source)
    }

    /// What is earning right now, or nil.
    ///
    /// Only the frontmost thing can earn, and one tick has exactly one
    /// answer, so double counting cannot happen (CLAUDE.md section 3.1).
    public func productiveSourceNow() -> String? {
        guard let front = frontmostBundleID() else { return nil }
        let list = productive()

        // Is the frontmost app itself productive? An editor, a terminal.
        if let target = list.match(bundleID: front) {
            return target.name
        }

        // Otherwise, if the frontmost app is a browser we can read, is its
        // active tab productive? A LeetCode problem page.
        guard let browser = SupportedBrowser.allCases.first(where: { $0.bundleID == front }),
              let url = activeTabURL(browser),
              let target = list.match(url: url)
        else { return nil }
        return target.name
    }
}
