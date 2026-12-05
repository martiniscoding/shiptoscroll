import SwiftUI
import AppKit

/// What sits in the menu bar itself (CLAUDE.md section 5.2): a single-colour
/// lamb silhouette as a template image, with the time beside it when
/// unlocked.
///
/// A template image is drawn by macOS in the menu bar's own colour, so it
/// follows light and dark mode and the highlight state without us doing
/// anything.
struct MenuBarLabel: View {
    @ObservedObject var coordinator: Coordinator

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: Self.glyph)
            if !coordinator.isLocked {
                Text(short)
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
            }
        }
    }

    /// Minutes while there are minutes left, then seconds for the last one,
    /// so the number never takes more room than it needs.
    private var short: String {
        let seconds = coordinator.secondsLeft
        return seconds >= 60 ? "\(seconds / 60)m" : "\(seconds)s"
    }

    /// The lamb silhouette, drawn once and marked as a template.
    static let glyph: NSImage = {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath()
            // A simple woolly outline: three bumps for the fleece and a
            // squared-off face. Kept deliberately plain because at 18 points
            // in a menu bar, detail turns to mud.
            path.appendOval(in: NSRect(x: 2.0, y: 6.5, width: 7.0, height: 7.0))
            path.appendOval(in: NSRect(x: 5.5, y: 8.5, width: 7.5, height: 7.5))
            path.appendOval(in: NSRect(x: 4.0, y: 4.0, width: 8.0, height: 7.0))
            path.appendRoundedRect(NSRect(x: 10.5, y: 5.0, width: 5.5, height: 6.5),
                                   xRadius: 2.2, yRadius: 2.2)
            // Ear.
            path.appendOval(in: NSRect(x: 9.8, y: 9.6, width: 3.2, height: 2.0))
            NSColor.black.setFill()
            path.fill()
            _ = rect
            return true
        }
        image.isTemplate = true
        return image
    }()
}
