import Foundation
import AppKit

/// Finds the apps on this Mac that onboarding should offer
/// (CLAUDE.md section 4.2).
///
/// The bundle IDs below are the ones to verify on a real machine before
/// release; a guess that is wrong simply means the app is never found, which
/// fails quietly and is hard to notice.
public enum InstalledApps {

    /// Editors, IDEs and terminals, pre-selected when present.
    public static let codingCandidates: [(id: String, name: String)] = [
        ("com.microsoft.VSCode",            "Visual Studio Code"),   // verified
        ("com.apple.dt.Xcode",              "Xcode"),                // verified
        ("com.todesktop.230313mzl4w4u92",   "Cursor"),
        ("dev.zed.Zed",                     "Zed"),
        ("com.jetbrains.intellij",          "IntelliJ IDEA"),
        ("com.jetbrains.intellij.ce",       "IntelliJ IDEA CE"),
        ("com.jetbrains.pycharm",           "PyCharm"),
        ("com.jetbrains.WebStorm",          "WebStorm"),
        ("com.jetbrains.goland",            "GoLand"),
        ("com.jetbrains.rider",             "Rider"),
        ("com.apple.Terminal",              "Terminal"),             // verified
        ("com.googlecode.iterm2",           "iTerm2"),
        ("dev.warp.Warp-Stable",            "Warp"),
        ("com.mitchellh.ghostty",           "Ghostty"),
        ("com.github.GitHubClient",         "GitHub Desktop"),
        ("com.sublimetext.4",               "Sublime Text"),
        ("com.neovide.neovide",             "Neovide"),
        ("com.postmanlabs.mac",             "Postman"),              // verified
        ("org.jkiss.dbeaver.core.product",  "DBeaver"),              // verified
    ]

    /// Common distractions that exist as Mac apps.
    public static let distractionCandidates: [(id: String, name: String)] = [
        ("maccatalyst.com.atebits.Tweetie2", "X"),
        ("com.hnc.Discord",                  "Discord"),
        ("com.tinyspeck.slackmacgap",        "Slack"),
        ("com.spotify.client",               "Spotify"),
        ("com.netflix.Netflix",              "Netflix"),
        ("com.apple.TV",                     "Apple TV"),
        ("org.mozilla.firefox",              "Firefox"),
        ("com.tdesktop.Telegram",            "Telegram"),             // verified
        ("net.whatsapp.WhatsApp",            "WhatsApp"),             // verified
    ]

    public static func isInstalled(_ bundleID: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
    }

    /// The coding apps actually present, as list targets.
    public static func installedCodingApps() -> [Target] {
        codingCandidates
            .filter { isInstalled($0.id) }
            .map { .app(bundleID: $0.id, name: $0.name) }
    }

    public static func installedDistractionApps() -> [Target] {
        distractionCandidates
            .filter { isInstalled($0.id) }
            .map { .app(bundleID: $0.id, name: $0.name) }
    }

    /// Everything the user has running with a Dock icon, for
    /// "Add from running apps".
    public static func runningApps() -> [Target] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let id = app.bundleIdentifier, let name = app.localizedName else { return nil }
                return .app(bundleID: id, name: name)
            }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    /// Reads the bundle ID out of an .app the user picked in a file panel.
    public static func target(forAppAt url: URL) -> Target? {
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return nil }
        let name = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
            ?? (bundle.infoDictionary?["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return .app(bundleID: id, name: name)
    }

    /// The problem-page rules that make the productive list developer-shaped
    /// out of the box (CLAUDE.md section 3).
    public static var problemPages: [Target] {
        [
            .site(domain: "leetcode.com",   pathPrefix: "/problems", name: "LeetCode"),
            .site(domain: "codeforces.com", pathPrefix: "/problemset", name: "Codeforces"),
            .site(domain: "codeforces.com", pathPrefix: "/contest", name: "Codeforces"),
            .site(domain: "hackerrank.com", pathPrefix: "/challenges", name: "HackerRank"),
        ]
    }

    /// The distraction sites checked by default (CLAUDE.md section 5.1).
    public static var defaultDistractionSites: [Target] {
        [
            .site(domain: "x.com",         pathPrefix: nil, name: "X"),
            .site(domain: "twitter.com",   pathPrefix: nil, name: "X"),
            .site(domain: "youtube.com",   pathPrefix: nil, name: "YouTube"),
            .site(domain: "instagram.com", pathPrefix: nil, name: "Instagram"),
            .site(domain: "reddit.com",    pathPrefix: nil, name: "Reddit"),
        ]
    }
}
