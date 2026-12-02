import SwiftUI
import AppKit
import CoreText

/// Type rules from CLAUDE.md section 6:
///   - system font (SF) for all UI,
///   - Instrument Serif only for big emotional moments (the step headings),
///   - JetBrains Mono only for code and paths (repo names, ~/code).
///
/// macOS does not ship either custom font, so we register the .ttf files that
/// live in Resources/fonts at launch. `CTFontManagerRegisterFontsForURL` adds a
/// font to this process only; nothing is installed on the user's Mac.
public enum Fonts {
    /// Set to false if a font file is missing, so the views fall back to a
    /// system equivalent instead of silently rendering in the default font.
    private(set) static var serifAvailable = false
    private(set) static var monoAvailable = false

    static let serifName = "Instrument Serif"
    static let monoName = "JetBrains Mono"

    /// Call once, before the first window appears.
    public static func registerBundledFonts() {
        serifAvailable = register("InstrumentSerif-Regular")
        monoAvailable = register("JetBrainsMono")
    }

    private static func register(_ name: String) -> Bool {
        // Bundle.resources is the app bundle under Xcode, SwiftPM's own
        // generated bundle otherwise.
        guard let url = Bundle.resources.url(forResource: name, withExtension: "ttf", subdirectory: "fonts")
            ?? Bundle.resources.url(forResource: name, withExtension: "ttf")
        else { return false }
        var error: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        return ok
    }

    /// Big serif heading ("Your feed can wait.", "What should we lock?").
    static func display(_ size: CGFloat) -> Font {
        serifAvailable ? .custom(serifName, size: size) : .system(size: size, design: .serif)
    }

    /// Code and paths. JetBrains Mono's TTF is variable, so we ask for the
    /// weight we want and let the system pick the instance.
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        monoAvailable
            ? .custom(monoName, size: size).weight(weight)
            : .system(size: size, weight: weight, design: .monospaced)
    }
}
