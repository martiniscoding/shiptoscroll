import SwiftUI

// The building blocks every onboarding step is made of. Keeping them here
// means a change to, say, the checkbox shows up on all seven screens at once.

// MARK: - Buttons

/// Filled accent button: "Continue", "Start 7-day free trial", "Allow".
struct PrimaryButton: View {
    let title: String
    var wide = false
    let action: () -> Void

    // Tracks the pointer so we can darken to accentHover, the way the
    // website's buttons behave.
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, wide ? 34 : 20)
                .padding(.vertical, wide ? 13 : 9)
                .frame(maxWidth: wide ? .infinity : nil)
                .background(
                    RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                        .fill(hovering ? Token.accentHover : Token.accent)
                )
        }
        // .plain strips AppKit's grey bezel so our own background shows.
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// White button with a hairline border: "Back", "Change folder", "Add".
struct SecondaryButton: View {
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Token.ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                        .fill(hovering ? Token.skyTint : Token.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                        .stroke(Token.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Underlined text link: "I have a license key", "Skip".
struct LinkButton: View {
    let title: String
    var underlined = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Token.accent)
                .underline(underlined)
        }
        .buttonStyle(.plain)
    }
}

/// Dashed outline used for the two "add something" affordances.
/// `capsule` switches between the pill (step 3) and the rectangle (step 2).
struct DashedButton: View {
    let title: String
    var capsule = false
    var height: CGFloat? = nil
    let action: () -> Void

    private var radius: CGFloat { capsule ? 100 : Metrics.buttonRadius }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Token.accent)
                .frame(maxWidth: capsule ? nil : .infinity)
                .padding(.horizontal, capsule ? 16 : 12)
                .frame(height: height ?? (capsule ? 34 : 48))
                .background(
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(
                            Token.lineStrong,
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Checkboxes

/// The square tick used everywhere. Drawn by hand rather than using
/// SwiftUI's Toggle so it matches the design at every size.
struct CheckBox: View {
    let isOn: Bool
    var size: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(isOn ? Token.accent : Token.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isOn ? Token.accent : Token.lineStrong, lineWidth: 1)
            )
            .overlay(
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.55, weight: .bold))
                    .foregroundStyle(.white)
                    .opacity(isOn ? 1 : 0)
            )
            .frame(width: size, height: size)
    }
}

/// A full-width tickable card: the websites and apps on step 2.
/// Selected cards go sky-tinted with an accent border.
struct CheckCard: View {
    let title: String
    @Binding var isOn: Bool
    var logo: Logo? = nil
    var height: CGFloat = 48

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 9) {
                CheckBox(isOn: isOn)
                if let logo {
                    LogoView(logo: logo, size: 18)
                }
                Text(title)
                    .font(.system(size: 14))
                    .foregroundStyle(Token.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                    .fill(isOn ? Token.skyTint : Token.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                    .stroke(isOn ? Token.accent.opacity(0.45) : Token.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// The pill form of the same idea: coding apps on step 3.
struct CheckChip: View {
    let title: String
    @Binding var isOn: Bool
    var logo: Logo? = nil

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 7) {
                CheckBox(isOn: isOn, size: 16)
                if let logo {
                    LogoView(logo: logo, size: 17)
                }
                Text(title)
                    .font(.system(size: 14))
                    .foregroundStyle(Token.ink)
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(Capsule().fill(isOn ? Token.skyTint : Token.surface))
            .overlay(Capsule().stroke(isOn ? Token.accent.opacity(0.45) : Token.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cards and rows

/// White card with a hairline border. Rows inside it are separated by
/// `CardDivider`, which is why the card clips its contents.
struct Card<Content: View>: View {
    var padding: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.surface))
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .stroke(Token.line, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius))
    }
}

struct CardDivider: View {
    var body: some View {
        Rectangle().fill(Token.line).frame(height: 1)
    }
}

/// One row of a card: a label (with an optional second line) on the left and
/// whatever control belongs on the right.
struct CardRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var logo: Logo? = nil
    var titleFont: Font = .system(size: 14)
    var minHeight: CGFloat = Metrics.rowHeight
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 11) {
            if let logo {
                LogoView(logo: logo, size: 20)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(titleFont)
                    .foregroundStyle(Token.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Token.muted)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 14)
        .frame(minHeight: minHeight)
    }
}

/// Sky-tinted note with a shield, used for the two privacy promises.
struct NoteBox: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "shield")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Token.accent)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Token.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.skyTint))
    }
}

// MARK: - Value controls

/// The "− +15 min +" control on step 5. One bordered box with two dividers,
/// rather than three separate buttons, so it reads as a single field.
struct StepperControl: View {
    @Binding var minutes: Int
    var step: Int = 5
    var range: ClosedRange<Int> = 5...120

    var body: some View {
        HStack(spacing: 0) {
            stepButton("minus") {
                minutes = max(range.lowerBound, minutes - step)
            }
            .disabled(minutes <= range.lowerBound)

            Rectangle().fill(Token.line).frame(width: 1, height: 28)

            Text("+\(minutes) min")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Token.ink)
                .frame(width: 68)

            Rectangle().fill(Token.line).frame(width: 1, height: 28)

            stepButton("plus") {
                minutes = min(range.upperBound, minutes + step)
            }
            .disabled(minutes >= range.upperBound)
        }
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 7).fill(Token.surface))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Token.line, lineWidth: 1))
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Token.inkSoft)
                .frame(width: 30, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A drop-down styled to match `StepperControl`: the same bordered box, with
/// the current choice on the left and a chevron on the right.
///
/// We build it from `Menu` rather than `Picker(.menu)` because AppKit's
/// pop-up button draws its own bezel, which fights the card it sits in (and
/// rendered as nothing at all once `.fixedSize()` was applied inside the
/// card's clip shape). `Menu` with the borderless style draws exactly the
/// label we give it, and the `Button`s inside still get keyboard and
/// VoiceOver support for free.
struct MenuField<T: Hashable>: View {
    @Binding var selection: T
    let options: [(value: T, label: String)]
    var width: CGFloat = 130

    /// The label of the selected option, or the first one if the stored value
    /// somehow isn't in the list any more.
    private var currentLabel: String {
        options.first { $0.value == selection }?.label ?? options.first?.label ?? ""
    }

    var body: some View {
        Menu {
            ForEach(options, id: \.value) { option in
                Button(option.label) { selection = option.value }
            }
        } label: {
            HStack(spacing: 6) {
                Text(currentLabel)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Token.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Token.muted)
            }
            .padding(.horizontal, 10)
            .frame(width: width, height: 30)
            .background(RoundedRectangle(cornerRadius: 7).fill(Token.surface))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Token.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        // `.button` + `.plain` is what keeps our own box: the borderless
        // menu style throws the label view away and keeps only its text.
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

// MARK: - Progress

/// The seven dashes at the bottom left. Steps already passed and the current
/// step are accent; the rest stay on the hairline colour.
struct ProgressDashes: View {
    let current: Int   // 1-based
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...total, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? Token.accent : Token.line)
                    .frame(width: 26, height: 3)
            }
        }
    }
}

/// Small uppercase-free section label above a group ("Websites", "Earning").
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Token.ink)
    }
}
