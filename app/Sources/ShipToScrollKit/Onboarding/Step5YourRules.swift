import SwiftUI

/// Step 5: the numbers behind the vault. Every one of these is a default the
/// user can change here or later in Settings (CLAUDE.md 3.3).
struct Step5YourRules: View {
    @EnvironmentObject private var model: OnboardingModel

    /// Midnight through 11 PM, formatted the way the picker shows them.
    private var dayStartOptions: [(value: Int, label: String)] {
        (0..<24).map { hour in
            let suffix = hour < 12 ? "AM" : "PM"
            let display = hour % 12 == 0 ? 12 : hour % 12
            return (hour, "\(display):00 \(suffix)")
        }
    }

    var body: some View {
        StepBody(spacing: 18) {
            StepHeading(
                title: "Your rules",
                subtitle: "These defaults work for most people. You can change them anytime in Settings."
            )

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Earning")

                Card {
                    CardRow(title: "Each push adds") {
                        StepperControl(minutes: $model.minutesPerPush)
                    }
                    CardDivider()
                    CardRow(title: "Every hour of active coding adds") {
                        StepperControl(minutes: $model.minutesPerCodingHour)
                    }
                    CardDivider()
                    CardRow(title: "Most you can earn in a day") {
                        MenuField(
                            selection: $model.dailyLimit,
                            options: OnboardingModel.DailyLimit.allCases.map { ($0, $0.label) }
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Your day")

                Card {
                    CardRow(
                        title: "My day starts at",
                        subtitle: "Your vault refreshes then. Late-night coding still counts for today."
                    ) {
                        MenuField(selection: $model.dayStartHour, options: dayStartOptions)
                    }
                    CardDivider()
                    CardRow(title: "Unused time that carries over") {
                        MenuField(
                            selection: $model.carryover,
                            options: OnboardingModel.Carryover.allCases.map { ($0, $0.label) }
                        )
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}
