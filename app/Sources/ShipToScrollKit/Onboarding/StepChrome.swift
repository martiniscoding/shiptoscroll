import SwiftUI

/// The heading block every step from 2 onwards opens with: a big serif
/// question and one line of plain explanation under it.
struct StepHeading: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Fonts.display(34))
                .foregroundStyle(Token.ink)
            Text(subtitle)
                .font(.system(size: 13.5))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Wraps a step's content in the shared padding, so the heading of every
/// screen lands in exactly the same place.
struct StepBody<Content: View>: View {
    var spacing: CGFloat = 20
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 28)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Bordered text field matching the design: a plain field inside our own
/// rounded rectangle, because AppKit's bordered style has its own look.
struct FieldBox: View {
    let placeholder: String
    @Binding var text: String
    var monospaced = false

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(monospaced ? Fonts.mono(13) : .system(size: 13.5))
            .foregroundStyle(Token.ink)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: Metrics.buttonRadius).fill(Token.surface))
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                    .stroke(Token.line, lineWidth: 1)
            )
    }
}

/// Lays tick-cards out three to a row, the grid used on step 2.
struct ChoiceGrid: View {
    @Binding var choices: [OnboardingModel.Choice]
    var columns = 3

    private var layout: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: columns)
    }

    var body: some View {
        LazyVGrid(columns: layout, spacing: 10) {
            // Indices rather than the elements themselves, so each card can
            // bind straight into the array and toggle it in place.
            ForEach($choices) { $choice in
                CheckCard(title: choice.name, isOn: $choice.isOn, logo: choice.logo)
            }
        }
    }
}
