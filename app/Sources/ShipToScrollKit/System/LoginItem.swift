import Foundation
import AppKit
import ServiceManagement

/// Launch at login, and the one System Settings pane we ever send people to
/// (CLAUDE.md sections 4.6 and 4.3).
public enum LoginItem {

    /// `SMAppService.mainApp` is the modern replacement for the old login
    /// items API: it registers the app itself, with no helper bundle and no
    /// deprecated shared file list.
    public static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                // Already registered is not an error worth surfacing.
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Registration fails for an app that is not in /Applications,
            // which is exactly the case while developing. Nothing the user
            // can act on, so it stays quiet.
            NSLog("ShipToScroll: could not change login item: \(error.localizedDescription)")
        }
    }

    public static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Opens Privacy & Security > Automation, where a denied browser
    /// permission has to be turned back on by hand. macOS gives no API to
    /// re-ask once the user has said no.
    public static func openAutomationSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!
        NSWorkspace.shared.open(url)
    }
}
