import SwiftUI

/// Step 6: the permissions macOS will ask about. Reading a browser's address
/// bar needs Automation permission per browser, granted the first time we
/// send that browser an Apple Event, so each one gets its own button.
struct Step6Permissions: View {
    @EnvironmentObject private var coordinator: Coordinator
    @EnvironmentObject private var model: OnboardingModel

    var body: some View {
        StepBody(spacing: 16) {
            StepHeading(
                title: "A few permissions",
                subtitle: "macOS will ask you to confirm each one. This is what lets ShipToScroll do its job."
            )

            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel(text: "Browser control")
                    Text("So we can see which site is open and send a locked tab to the lock page.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Token.muted)
                }

                Card {
                    ForEach(Array(model.browsers.enumerated()), id: \.element.id) { index, browser in
                        CardRow(title: browser.name, logo: browser.logo, minHeight: 52) {
                            if browser.allowed {
                                // Granted: a quiet confirmation, no button to
                                // press a second time.
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .semibold))
                                    Text("Allowed")
                                        .font(.system(size: 13.5, weight: .medium))
                                }
                                .foregroundStyle(Token.accent)
                            } else {
                                PrimaryButton(title: "Allow") {
                                    model.requestPermission(for: browser, using: coordinator.browsers)
                                }
                            }
                        }

                        if index < model.browsers.count - 1 { CardDivider() }
                    }
                }
            }

            Card {
                CardRow(
                    title: "Notifications",
                    subtitle: "For \"+15 min earned\" and when your vault runs low",
                    minHeight: 58
                ) {
                    if model.notificationsAllowed {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Allowed")
                                .font(.system(size: 13.5, weight: .medium))
                        }
                        .foregroundStyle(Token.accent)
                    } else {
                        SecondaryButton(title: "Allow") {
                            coordinator.requestNotificationPermission()
                            model.notificationsAllowed = true
                        }
                    }
                }
                CardDivider()
                CardRow(
                    title: "Open ShipToScroll when your Mac starts",
                    subtitle: "It lives quietly in your menu bar",
                    minHeight: 58
                ) {
                    Button { model.openAtLogin.toggle() } label: {
                        CheckBox(isOn: model.openAtLogin)
                    }
                    .buttonStyle(.plain)
                }
            }

            NoteBox(text: "Everything stays on this Mac. We check the current address against your list and never store your browsing history, read your screen or record what you type.")

            Spacer(minLength: 0)
        }
    }
}
