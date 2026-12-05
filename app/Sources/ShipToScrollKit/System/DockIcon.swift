import AppKit

/// Shows or hides the Dock icon at runtime.
///
/// `NSApp.setActivationPolicy` is the only way to do this without relaunching.
/// Going from .accessory to .regular needs an activate() afterwards or the
/// app ends up with a Dock icon but no focus, which looks broken.
enum DockIcon {

    @MainActor
    static func apply(show: Bool) {
        let wanted: NSApplication.ActivationPolicy = show ? .regular : .accessory
        guard NSApp.activationPolicy() != wanted else { return }
        NSApp.setActivationPolicy(wanted)
        if show {
            // Without this the icon appears but the app stays behind
            // everything, so the first click on it does nothing visible.
            NSApp.activate(ignoringOtherApps: false)
        }
    }
}
