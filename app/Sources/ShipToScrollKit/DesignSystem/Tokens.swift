import SwiftUI

/// The colour palette from CLAUDE.md section 6. Every colour in the app comes
/// from here, so there are no one-off hex values scattered through the views.
///
/// `Color(hex:)` is a small helper: SwiftUI has no hex initialiser of its own,
/// so we pull the red, green and blue bytes out of the number by shifting.
extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum Token {
    // Text
    static let ink = Color(hex: 0x13233F)        // headings and primary text
    static let inkSoft = Color(hex: 0x24365A)    // secondary text
    static let muted = Color(hex: 0x4D5E7C)      // captions, helper lines

    // Action
    static let accent = Color(hex: 0x2C5FD0)     // buttons, checks, highlights
    static let accentHover = Color(hex: 0x1E4AA8)

    // Surfaces
    static let sky = Color(hex: 0xF4F8FD)        // window background
    static let skyTint = Color(hex: 0xEEF4FB)    // selected rows, soft cards
    static let surface = Color(hex: 0xFFFFFF)    // cards on top of sky

    // Borders
    static let line = Color(hex: 0xD5E1F0)
    static let lineStrong = Color(hex: 0xC9D7EA)

    // Accents used sparingly
    static let lightBlue = Color(hex: 0x9DBBEA)
    static let amber = Color(hex: 0xE8A33D)
}

/// Shared geometry so every card, chip and button agrees on its corners and
/// the window keeps one rhythm of spacing.
enum Metrics {
    static let windowWidth: CGFloat = 760
    static let windowHeight: CGFloat = 640

    /// Side padding for the content area of every step.
    static let gutter: CGFloat = 40

    static let cardRadius: CGFloat = 10
    static let buttonRadius: CGFloat = 8
    static let rowHeight: CGFloat = 56
}
