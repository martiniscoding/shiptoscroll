import SwiftUI
import AppKit

/// The painted panel down the left of the first and last onboarding screens.
///
/// Both use the same lake painting as the website's hero; they differ only in
/// which part of it is showing. The painting is 2.3:1 and the panel is taller
/// than it is wide, so `scaledToFill` plus an alignment picks the crop:
/// `.leading` keeps the tree and the sitting lamb, `.trailing` the open water.
struct ArtPanel<Decoration: View, Overlay: View>: View {
    var crop: Alignment = .leading
    var width: CGFloat = 300
    /// Drawn over the painting but under the card: the celebrating lamb and
    /// the confetti on the last screen.
    @ViewBuilder var decoration: Decoration
    /// Drawn on top of everything, inset from the panel's edges.
    @ViewBuilder var overlay: Overlay

    private var painting: NSImage? {
        guard let url = Bundle.resources.url(forResource: "hero", withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // GeometryReader so the painting can be sized to the panel it
            // has to fill; `crop` then decides which part of the overflow
            // stays visible.
            GeometryReader { geo in
                if let painting {
                    Image(nsImage: painting)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: crop)
                        // A fill overflows its frame, so it has to be clipped
                        // or it paints over the column beside it.
                        .clipped()
                } else {
                    Token.skyTint
                }
            }

            decoration
                .frame(width: width)
                .frame(maxHeight: .infinity)
                .allowsHitTesting(false)

            overlay
                .padding(16)
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .clipped()
    }
}

/// The white card floating over the painting: what the vault looks like in
/// use. On the welcome screen it previews a good day; on the last screen it
/// shows the welcome bonus the user just earned.
struct VaultCard: View {
    let time: String
    var caption: String? = nil
    /// 0 to 1, how full the bar is.
    var fill: Double
    var rows: [(label: String, amount: String)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Your vault")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Token.inkSoft)
                Spacer(minLength: 8)
                if let caption {
                    Text(caption)
                        .font(.system(size: 11))
                        .foregroundStyle(Token.muted)
                }
            }

            Text(time)
                .font(Fonts.display(34))
                .foregroundStyle(Token.ink)
                .padding(.top, 2)

            // Track and fill, drawn as two capsules.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Token.line)
                    Capsule()
                        .fill(Token.accent)
                        .frame(width: max(4, geo.size.width * fill))
                }
            }
            .frame(height: 4)
            .padding(.top, 8)

            if !rows.isEmpty {
                VStack(spacing: 5) {
                    ForEach(rows, id: \.label) { row in
                        HStack(spacing: 8) {
                            Text(row.label)
                                .font(.system(size: 11.5))
                                .foregroundStyle(Token.inkSoft)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text(row.amount)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Token.accent)
                        }
                    }
                }
                .padding(.top, 10)
            }
        }
        .padding(12)
        .frame(width: 212, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Token.surface))
        .shadow(color: Token.ink.opacity(0.18), radius: 12, x: 0, y: 4)
    }
}

/// Paper confetti for the last screen: a scatter of small blue and amber
/// sticks over the painting. Fixed positions rather than random, so the
/// screen looks the same every time it is opened.
struct Confetti: View {
    private let pieces: [(x: CGFloat, y: CGFloat, angle: Double, color: Color)] = [
        (0.14, 0.60, -25, Token.accent),
        (0.30, 0.52, 40, Token.amber),
        (0.52, 0.58, -12, Token.lightBlue),
        (0.72, 0.50, 32, Token.amber),
        (0.86, 0.62, -38, Token.accent),
        (0.22, 0.76, 18, Token.amber),
        (0.44, 0.70, -45, Token.accent),
        (0.66, 0.74, 24, Token.lightBlue),
        (0.80, 0.84, -20, Token.amber),
        (0.10, 0.86, 35, Token.lightBlue),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(piece.color)
                    .frame(width: 5, height: 12)
                    .rotationEffect(.degrees(piece.angle))
                    .position(x: geo.size.width * piece.x, y: geo.size.height * piece.y)
            }
        }
    }
}

/// A round icon badge, filled when it is the step being described and quiet
/// otherwise. Used down the left of the welcome screen's three stages and
/// beside the summary rows on the last screen.
struct IconBadge: View {
    let symbol: String
    var filled = false
    var size: CGFloat = 26

    var body: some View {
        Circle()
            .fill(filled ? Token.accent : Token.skyTint)
            .overlay(
                Circle().stroke(filled ? Color.clear : Token.line, lineWidth: 1)
            )
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(filled ? Color.white : Token.accent)
            )
            .frame(width: size, height: size)
    }
}

/// A small outlined capsule, for naming the things that get locked.
struct Pill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(Token.inkSoft)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule().fill(Token.surface))
            .overlay(Capsule().stroke(Token.line, lineWidth: 1))
    }
}
