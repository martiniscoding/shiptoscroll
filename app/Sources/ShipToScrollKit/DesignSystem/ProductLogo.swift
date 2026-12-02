import SwiftUI
import AppKit

/// ShipToScroll's own logo: the app icon, and the icon with the name under
/// it. Loaded by URL for the same reason `LambView` is (see LambImage.swift):
/// `Image(_:bundle:)` expects an asset catalog and draws nothing for the
/// loose PNGs in our resource bundle.
struct AppIconView: View {
    var size: CGFloat = 104

    private var image: NSImage? {
        guard let url = Bundle.resources.url(forResource: "app-icon", withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        }
    }
}

/// The icon above the product name: the same lockup the website's navbar
/// uses, so the app opens on something the user recognises from the site.
struct BrandLockup: View {
    var iconSize: CGFloat = 104
    var nameSize: CGFloat = 17

    var body: some View {
        VStack(spacing: 10) {
            AppIconView(size: iconSize)

            Text("ShipToScroll")
                .font(.system(size: nameSize, weight: .semibold))
                .foregroundStyle(Token.ink)
        }
    }
}
