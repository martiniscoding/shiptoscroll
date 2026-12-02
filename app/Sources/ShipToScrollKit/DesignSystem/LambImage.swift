import SwiftUI
import AppKit

/// The three lamb moods (CLAUDE.md 6): calm, unimpressed, celebrating.
enum Lamb: String {
    case calm = "lamb-calm"
    case unimpressed = "lamb-unimpressed"
    case celebrating = "lamb-celebrating"
}

/// Draws a lamb at a given height.
///
/// Why not plain `Image("lamb-calm", bundle: .module)`: that form expects an
/// asset catalog, and our PNGs are loose files copied into the resource
/// bundle, so it silently draws nothing. Loading the file by URL and handing
/// SwiftUI the `NSImage` always works.
struct LambView: View {
    let mood: Lamb
    var height: CGFloat

    private var image: NSImage? {
        guard let url = Bundle.resources.url(forResource: mood.rawValue, withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(height: height)
        }
        // A missing file draws nothing rather than a broken-image box: the
        // lamb is decoration, and no screen depends on it being there.
    }
}
