import SwiftUI

// The small pieces the dashboard is built from. They follow the same house
// style as Controls.swift: white card, hairline border, our own colours.

/// A white panel with a hairline border. `Card` in Controls.swift clips its
/// contents for divider rows; the dashboard wants plain padded boxes, so this
/// is the simpler version of the same shape.
struct Panel<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.surface))
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .stroke(Token.line, lineWidth: 1)
            )
    }
}

/// One number with a caption above and a note below: Built, Scrolled, Streak,
/// Pushes, Problems solved, "The lamb said meh".
///
/// `swatch` draws the little blue or amber square next to the caption, so the
/// chart legend and the cards agree on which colour means what.
struct StatCard: View {
    let caption: String
    let value: String
    var note: String? = nil
    var swatch: Color? = nil
    /// Set when the note is a comparison and should read as plain muted text
    /// rather than a label. Kept separate so a future red/green treatment has
    /// somewhere to go; CLAUDE.md 6 says bad days are not red warnings.
    var valueFont: Font = Fonts.display(32)

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if let swatch {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(swatch)
                            .frame(width: 9, height: 9)
                    }
                    Text(caption)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Token.muted)
                }

                Text(value)
                    .font(valueFont)
                    .foregroundStyle(Token.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let note {
                    Text(note)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Token.muted)
                        .lineLimit(1)
                }

                // Keeps the caption at the top of the card whether or not
                // there is a note under the number.
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// The hero card: the ship ratio, in big accent serif, with the celebrating
/// lamb beside it.
struct ShipRatioCard: View {
    let stats: DashboardStats

    var body: some View {
        Panel(padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Ship ratio")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Token.ink)

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let ratio = stats.shipRatio {
                            // The x is part of the number, so it stays in the
                            // serif but a size down, the way the design has it.
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(Format.ratio(ratio))
                                    .font(Fonts.display(52))
                                Text("\u{00D7}")
                                    .font(Fonts.display(38))
                            }
                            .foregroundStyle(Token.accent)

                            Text("more time building than scrolling")
                                .font(.system(size: 13))
                                .frame(maxWidth: 160, alignment: .leading)
                                .foregroundStyle(Token.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            // No scrolling at all: a ratio would divide by zero.
                            Text("All build")
                                .font(Fonts.display(40))
                                .foregroundStyle(Token.accent)
                            Text("You haven't scrolled \(stats.range.title.lowercased()).")
                                .font(.system(size: 13))
                                .foregroundStyle(Token.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 4)

                    // Fixed size and a layout priority, so the copy beside it
                    // wraps rather than pushing the lamb out of the card.
                    LambView(mood: .celebrating, height: 76)
                        .frame(width: 84)
                        .layoutPriority(1)
                }
                .padding(.top, 10)

                Spacer(minLength: 8)

                if let previous = stats.previousShipRatio, let ratio = stats.shipRatio {
                    Text(previous <= ratio
                         ? "Up from \(Format.ratio(previous))\u{00D7} \(stats.range.previousLabel)"
                         : "Down from \(Format.ratio(previous))\u{00D7} \(stats.range.previousLabel)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Token.muted)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// Today / Week / Month. Drawn by hand rather than with SwiftUI's segmented
/// picker so the selected pill can be our white-on-sky instead of the system's.
struct RangePicker: View {
    @Binding var selection: DashboardStats.Range
    /// Ties the sliding pill to one animation across all three buttons.
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 2) {
            ForEach(DashboardStats.Range.allCases, id: \.self) { range in
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { selection = range }
                } label: {
                    Text(range.label)
                        .font(.system(size: 13, weight: selection == range ? .semibold : .regular))
                        .foregroundStyle(selection == range ? Token.ink : Token.muted)
                        .padding(.horizontal, 16)
                        .frame(height: 28)
                        .background {
                            if selection == range {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Token.surface)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                                    .shadow(color: Token.ink.opacity(0.08), radius: 1.5, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9).fill(Token.skyTint))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Token.line, lineWidth: 1))
    }
}

/// "Where you built" and "Where you scrolled": a name, a proportional bar and
/// the time. Bars are scaled against the biggest row, not against the total,
/// so the top row always fills the track and the rest read as fractions of it.
struct SourceList: View {
    let title: String
    let sources: [DashboardStats.Source]
    let tint: Color
    /// Shown when there is nothing to list yet, instead of an empty card.
    var emptyText: String

    private var maximum: Int {
        max(1, sources.map(\.seconds).max() ?? 1)
    }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Token.ink)

                if sources.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Token.muted)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 9) {
                        ForEach(sources) { source in
                            HStack(spacing: 10) {
                                Text(source.name)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(Token.inkSoft)
                                    .lineLimit(1)
                                    .frame(width: 92, alignment: .leading)

                                // GeometryReader gives the track its real width
                                // so the fill can be a fraction of it.
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(tint.opacity(0.16))
                                        Capsule()
                                            .fill(tint)
                                            .frame(width: max(6, geo.size.width * CGFloat(source.seconds) / CGFloat(maximum)))
                                    }
                                }
                                .frame(height: 8)

                                Text(Format.duration(source.seconds))
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(Token.ink)
                                    .frame(width: 58, alignment: .trailing)
                            }
                        }
                    }
                }
            }
        }
    }
}
