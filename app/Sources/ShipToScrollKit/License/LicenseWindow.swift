import SwiftUI

/// Shown when the trial runs out (CLAUDE.md section 8).
///
/// The tone stays the product's: this is not a wall with an alarm on it, it
/// is the lamb pointing out that the trial is over.
struct LicenseWindow: View {
    @ObservedObject var license: LicenseManager
    @State private var key = ""
    @State private var checking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your trial is over.")
                        .font(Fonts.display(32))
                        .foregroundStyle(Token.ink)
                    Text("Seven days of shipping first. A licence is one payment, no subscription.")
                        .font(.system(size: 13))
                        .foregroundStyle(Token.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                LambView(mood: .calm, height: 72)
            }

            Card {
                CardRow(title: "Licence key",
                        subtitle: "The one in your receipt email.") {
                    EmptyView()
                }
                CardDivider()
                HStack(spacing: 8) {
                    TextField("STS-XXXX-XXXX-XXXX", text: $key)
                        .textFieldStyle(.roundedBorder)
                        .font(Fonts.mono(12))
                        .onSubmit { activate() }
                    PrimaryButton(title: checking ? "Checking…" : "Activate") { activate() }
                        .disabled(checking || key.isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

            if let error = license.lastError {
                NoteBox(text: error)
            }

            HStack {
                PrimaryButton(title: "Buy a licence") {
                    NSWorkspace.shared.open(URL(string: "https://shiptoscroll.com/#pricing")!)
                }
                LinkButton(title: "Quit", underlined: false) { NSApp.terminate(nil) }
                Spacer()
            }

            Text("Your vault and settings are kept. Nothing is lost.")
                .font(.system(size: 11))
                .foregroundStyle(Token.muted)
        }
        .padding(28)
        .frame(width: 520)
        .background(Token.surface)
    }

    private func activate() {
        checking = true
        Task {
            _ = await license.activate(key: key)
            checking = false
        }
    }
}
