import Foundation
import AppKit

/// The browsers we can read and steer through Apple Events
/// (CLAUDE.md section 4.3).
///
/// There are only two scripting dialects here, not five: Safari has its own,
/// and everything Chromium-based (Chrome, Brave, Edge, Arc) answers the same
/// Chrome dictionary. Firefox has no AppleScript support at all, which is why
/// it is handled as a blocked *app* instead (section 4.3).
public enum SupportedBrowser: String, CaseIterable, Sendable {
    case safari
    case chrome
    case brave
    case edge
    case arc

    public var bundleID: String {
        switch self {
        case .safari: return "com.apple.Safari"
        case .chrome: return "com.google.Chrome"
        case .brave:  return "com.brave.Browser"
        case .edge:   return "com.microsoft.edgemac"
        case .arc:    return "company.thebrowser.Browser"
        }
    }

    public var name: String {
        switch self {
        case .safari: return "Safari"
        case .chrome: return "Google Chrome"
        case .brave:  return "Brave SupportedBrowser"
        case .edge:   return "Microsoft Edge"
        case .arc:    return "Arc"
        }
    }

    /// Safari says `current tab`, the Chromium family says `active tab`.
    var isSafariDialect: Bool { self == .safari }

    /// Installed on this Mac? Onboarding only shows an Allow button for
    /// browsers the user actually has (CLAUDE.md section 5.1 step 6).
    public var isInstalled: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
    }

    public var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    public static var installed: [SupportedBrowser] { allCases.filter(\.isInstalled) }
}

/// One tab, as the browser reported it.
public struct BrowserTab: Equatable, Sendable {
    public let browser: SupportedBrowser
    public let windowIndex: Int
    public let tabIndex: Int
    /// The tab the user sees in that window.
    public let isActive: Bool
    /// A minimised window is not "visible", so its tabs never drain the
    /// vault (CLAUDE.md section 3.1).
    public let isMinimized: Bool
    public let url: String
}
