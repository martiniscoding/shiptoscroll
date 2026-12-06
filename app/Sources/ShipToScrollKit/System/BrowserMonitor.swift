import Foundation
import AppKit

/// Reads tabs out of the supported browsers, and steers them when the vault
/// is empty (CLAUDE.md section 4.3).
///
/// Two things about Apple Events shape this whole file:
///
/// 1. **They are synchronous.** A call into a beachballing browser blocks the
///    caller until it answers. So every query runs on `queue`, never on the
///    main thread, and `inFlight` stops us from piling up work behind a
///    browser that has stopped answering. A hung browser costs us that
///    browser's polling, never the UI.
/// 2. **They need permission.** macOS asks the user once per
///    (our app, that browser) pair. Until they say yes, every call fails with
///    `errAEEventNotPermitted` (-1743). `permission(for:)` reports that so
///    onboarding can show Allow / Allowed per browser.
///
/// Point 1 is not only about responsiveness. While an Apple Event waits it
/// pumps a nested event loop, so on the main thread it can re-enter AppKit's
/// layout pass. That is why nothing here may be called from a SwiftUI
/// `body`, and why `permission(for:)` is async.
public final class BrowserMonitor: @unchecked Sendable {

    public enum Permission: Equatable, Sendable {
        case granted
        case denied
        /// Never asked, or the browser is not running so we cannot tell.
        case unknown
    }

    /// Apple's error for "the user has not allowed this automation".
    private static let notPermitted = -1743
    /// Apple's error for "that app is not running".
    private static let notRunning = -600
    /// Apple's error for "there is no app by that name". It means our own
    /// scripting name is wrong, not that the user said no, so it must never
    /// be mistaken for permission having been granted.
    private static let noSuchApp = -1728

    private let queue = DispatchQueue(label: "com.shiptoscroll.browser", qos: .utility)
    private var inFlight: Set<SupportedBrowser> = []
    private let lock = NSLock()

    public init() {}

    // MARK: Reading

    /// Every tab of every window of one browser.
    ///
    /// Returns an empty array when the browser is not running, has no
    /// windows, or has not been allowed yet: callers treat all three the
    /// same way, which is to say they do nothing.
    public func tabs(of browser: SupportedBrowser) -> [BrowserTab] {
        guard browser.isRunning else { return [] }
        guard let text = run(script: tabsScript(for: browser), browser: browser) else { return [] }
        return parse(text, browser: browser)
    }

    /// The URL the user is looking at in the frontmost browser window, which
    /// is what the earning tick asks about (CLAUDE.md section 4.2).
    public func activeTabURL(of browser: SupportedBrowser) -> String? {
        tabs(of: browser).first { $0.isActive && $0.windowIndex == 1 }?.url
    }

    /// Every tab a user can currently see: the active tab of each window
    /// that is not minimised, across every supported browser. This is the
    /// set the drain rule cares about, and it deliberately includes windows
    /// that are not frontmost so a blocked site parked on a second monitor
    /// still burns the vault (CLAUDE.md section 3.1).
    public func visibleTabs() -> [BrowserTab] {
        SupportedBrowser.allCases.flatMap { browser -> [BrowserTab] in
            guard browser.isInstalled, browser.isRunning else { return [] }
            return tabs(of: browser).filter { $0.isActive && !$0.isMinimized }
        }
    }

    /// Every tab everywhere, for the all-tabs sweep that runs while locked
    /// and kills background tabs and picture-in-picture video.
    public func allTabs() -> [BrowserTab] {
        SupportedBrowser.allCases.flatMap { browser -> [BrowserTab] in
            guard browser.isInstalled, browser.isRunning else { return [] }
            return tabs(of: browser)
        }
    }

    // MARK: Steering

    /// Sends one tab to a new address. Used to push a blocked tab to our lock
    /// page while the vault is empty.
    public func redirect(_ tab: BrowserTab, to url: String) {
        // Escape quotes and backslashes so a hostile URL cannot break out of
        // the AppleScript string literal.
        let safe = url.replacingOccurrences(of: "\\", with: "\\\\")
                      .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "\(tab.browser.name)"
            set URL of tab \(tab.tabIndex) of window \(tab.windowIndex) to "\(safe)"
        end tell
        """
        _ = run(script: script, browser: tab.browser)
    }

    /// Closes every private or incognito window of a browser.
    ///
    /// Chrome deliberately hides incognito windows from AppleScript, so a
    /// blocked site in one is invisible to us. The spec's answer is to close
    /// them while locked rather than pretend we can see them
    /// (CLAUDE.md section 4.3).
    public func closePrivateWindows(of browser: SupportedBrowser) {
        guard browser.isRunning else { return }
        let script: String
        if browser.isSafariDialect {
            // Safari does not expose a private flag, so this closes windows
            // whose tabs we cannot read at all, which is what a private
            // window looks like from out here.
            script = """
            tell application "Safari"
                repeat with w in (every window)
                    try
                        if (count of tabs of w) is 0 then close w
                    end try
                end repeat
            end tell
            """
        } else {
            script = """
            tell application "\(browser.name)"
                repeat with w in (every window)
                    try
                        if mode of w is "incognito" then close w
                    end try
                end repeat
            end tell
            """
        }
        _ = run(script: script, browser: browser)
    }

    // MARK: Permission

    /// Asks the browser a harmless question to find out whether automation
    /// has been allowed. Running this is what makes macOS show the prompt in
    /// the first place, so onboarding calls it behind the Allow button.
    ///
    /// Async, and deliberately so. An Apple Event is synchronous and pumps a
    /// nested event loop while it waits for the other app to answer. Run on
    /// the main thread, that nested loop re-enters AppKit's display cycle:
    /// called from inside a SwiftUI `body` it re-entered `NSHostingView
    /// .layout()` mid-update and AttributeGraph aborted the process. Off the
    /// main thread there is no layout pass to re-enter, and the UI keeps
    /// drawing while a wedged browser takes its time.
    public func permission(for browser: SupportedBrowser) async -> Permission {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.permissionNow(browser))
            }
        }
    }

    /// The question itself. Private, because the only safe way to ask it is
    /// the async form above.
    private func permissionNow(_ browser: SupportedBrowser) -> Permission {
        guard browser.isRunning else { return .unknown }
        var error: NSDictionary?
        let script = NSAppleScript(source: "tell application \"\(browser.name)\" to count windows")
        _ = script?.executeAndReturnError(&error)
        guard let error else { return .granted }
        let code = (error[NSAppleScript.errorNumber] as? Int) ?? 0
        switch code {
        case Self.notPermitted: return .denied
        case Self.notRunning:   return .unknown
        case Self.noSuchApp:    return .unknown
        // Any other error means the event got through and the browser simply
        // disliked the question, which still proves we are allowed.
        default:                return .granted
        }
    }

    // MARK: Running AppleScript

    /// Runs a script against one browser on the background queue.
    ///
    /// `inFlight` is the guard that keeps a wedged browser from wedging us:
    /// if the previous query to this browser has not come back, we skip this
    /// one instead of queueing behind it.
    private func run(script: String, browser: SupportedBrowser) -> String? {
        lock.lock()
        if inFlight.contains(browser) { lock.unlock(); return nil }
        inFlight.insert(browser)
        lock.unlock()

        defer {
            lock.lock(); inFlight.remove(browser); lock.unlock()
        }

        return queue.sync {
            var error: NSDictionary?
            let result = NSAppleScript(source: script)?.executeAndReturnError(&error)
            if error != nil { return nil }
            return result?.stringValue
        }
    }

    // MARK: Scripts

    /// One script per dialect, returning tab-separated lines:
    /// `windowIndex \t tabIndex \t isActive \t isMinimized \t url`.
    ///
    /// Everything is wrapped in `try` because browsers hand back windows that
    /// are not really browser windows (downloads, settings), and asking those
    /// for tabs throws.
    ///
    /// Note `set sep to character id 9` sitting *outside* the `tell` block.
    /// Inside one, the word `tab` means the browser's tab class rather than
    /// the tab character, so writing `& tab &` there silently emits the
    /// three letters "tab" and the parser below sees one field.
    private func tabsScript(for browser: SupportedBrowser) -> String {
        if browser.isSafariDialect {
            return """
            set out to ""
            set sep to character id 9
            tell application "Safari"
                set wi to 0
                repeat with w in windows
                    set wi to wi + 1
                    try
                        set mz to "0"
                        if miniaturized of w then set mz to "1"
                        set ai to 0
                        try
                            set ai to index of current tab of w
                        end try
                        set ti to 0
                        repeat with t in tabs of w
                            set ti to ti + 1
                            set act to "0"
                            if ti is ai then set act to "1"
                            set out to out & wi & sep & ti & sep & act & sep & mz & sep & (URL of t) & linefeed
                        end repeat
                    end try
                end repeat
            end tell
            return out
            """
        }
        return """
        set out to ""
        set sep to character id 9
        tell application "\(browser.name)"
            set wi to 0
            repeat with w in windows
                set wi to wi + 1
                try
                    set mz to "0"
                    try
                        if minimized of w then set mz to "1"
                    end try
                    set ai to active tab index of w
                    set ti to 0
                    repeat with t in tabs of w
                        set ti to ti + 1
                        set act to "0"
                        if ti is ai then set act to "1"
                        set out to out & wi & sep & ti & sep & act & sep & mz & sep & (URL of t) & linefeed
                    end repeat
                end try
            end repeat
        end tell
        return out
        """
    }

    private func parse(_ text: String, browser: SupportedBrowser) -> [BrowserTab] {
        text.split(separator: "\n").compactMap { line in
            let f = line.components(separatedBy: "\t")
            guard f.count >= 5,
                  let w = Int(f[0]), let t = Int(f[1]) else { return nil }
            let url = f[4...].joined(separator: "\t")
            guard !url.isEmpty else { return nil }
            return BrowserTab(browser: browser,
                              windowIndex: w,
                              tabIndex: t,
                              isActive: f[2] == "1",
                              isMinimized: f[3] == "1",
                              url: url)
        }
    }
}
