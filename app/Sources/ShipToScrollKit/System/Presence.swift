import Foundation
import AppKit

/// Is anyone actually at the Mac?
///
/// This is the one guard on the earning tick, and it matters more than it
/// looks (CLAUDE.md section 3.1). Displays sleep after a few idle minutes
/// while the Mac stays wide awake and timers keep firing, and the frontmost
/// app is still whatever it was. Without this, walking away from a desk with
/// the editor frontmost would quietly earn the entire daily limit.
///
/// It is still not input monitoring. We never look at the keyboard or the
/// mouse; we only listen for the system telling us the screen went away.
public final class Presence {

    /// False while the Mac is asleep, the screens are off, or the screen is
    /// locked. True otherwise.
    public private(set) var isUserPresent = true

    /// Called whenever that changes, so a visit in progress can be cut off.
    public var onChange: ((Bool) -> Void)?

    private var observers: [Any] = []
    private let distributed = DistributedNotificationCenter.default()

    public init() {
        let workspace = NSWorkspace.shared.notificationCenter

        // The Mac itself going to sleep and waking up.
        observe(workspace, NSWorkspace.willSleepNotification, present: false)
        observe(workspace, NSWorkspace.didWakeNotification, present: true)

        // The displays going dark while the Mac stays awake. This is the
        // case that would otherwise farm the daily limit.
        observe(workspace, NSWorkspace.screensDidSleepNotification, present: false)
        observe(workspace, NSWorkspace.screensDidWakeNotification, present: true)

        // The screen lock. These two names are long-standing but
        // undocumented, so treat them as a bonus rather than the only
        // defence: screens sleeping shortly afterwards covers the same case.
        observe(distributed, Notification.Name("com.apple.screenIsLocked"), present: false)
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked"), present: true)

        // Fast user switching counts as leaving too.
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification, present: false)
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification, present: true)
    }

    deinit {
        for observer in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            distributed.removeObserver(observer)
        }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, present: Bool) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            self?.set(present)
        }
        observers.append(token)
    }

    private func observe(_ center: DistributedNotificationCenter, _ name: Notification.Name, present: Bool) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            self?.set(present)
        }
        observers.append(token)
    }

    private func set(_ present: Bool) {
        guard present != isUserPresent else { return }
        isUserPresent = present
        onChange?(present)
    }
}
