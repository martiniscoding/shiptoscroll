import SwiftUI
import AppKit

/// Quit friction (CLAUDE.md section 4.6).
///
/// Quitting unlocks everything, so the lamb asks once before it happens. This
/// is friction, not a trap: there is always a way out, and "Quit" really does
/// quit. Strict mode, where a helper relaunches the app, is explicitly later.
enum QuitFriction {

    @MainActor
    static func attemptQuit(coordinator: Coordinator) {
        // Nothing is locked, so there is nothing to be gained by staying.
        guard coordinator.isLocked else { return quit(coordinator) }

        let alert = NSAlert()
        alert.messageText = "Meh. Quitting unlocks everything."
        alert.informativeText = coordinator.passesLeft > 0
            ? "Use an emergency pass instead? You have \(coordinator.passesLeft) left this month."
            : "You have no emergency passes left this month."
        alert.alertStyle = .warning

        if coordinator.passesLeft > 0 {
            alert.addButton(withTitle: "Use a pass")
        }
        alert.addButton(withTitle: "Quit anyway")
        alert.addButton(withTitle: "Cancel")

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()

        if coordinator.passesLeft > 0 {
            switch response {
            case .alertFirstButtonReturn:  coordinator.useEmergencyPass()
            case .alertSecondButtonReturn: quit(coordinator)
            default:                       break
            }
        } else {
            if response == .alertFirstButtonReturn { quit(coordinator) }
        }
    }

    @MainActor
    private static func quit(_ coordinator: Coordinator) {
        // Save before going: the debounced write would otherwise lose the
        // last few seconds of the vault.
        coordinator.stop()
        coordinator.store.saveNow()
        NSApp.terminate(nil)
    }
}
