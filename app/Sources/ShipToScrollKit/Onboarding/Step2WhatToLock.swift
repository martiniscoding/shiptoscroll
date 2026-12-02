import SwiftUI

/// Step 2: the lists of sites and apps that stay locked until the vault has
/// time in it. Everything here is editable later in Settings, which the
/// subtitle says so nobody feels they are deciding forever.
struct Step2WhatToLock: View {
    @EnvironmentObject private var model: OnboardingModel

    var body: some View {
        StepBody(spacing: 18) {
            StepHeading(
                title: "What should we lock?",
                subtitle: "These stay locked until you earn time. You can change this anytime in Settings."
            )

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Websites")
                ChoiceGrid(choices: $model.websites)

                // "Add a site": label, field, button on one line.
                HStack(spacing: 10) {
                    Text("Add a site")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Token.muted)
                    FieldBox(placeholder: "news.ycombinator.com", text: $model.newSite)
                        .onSubmit { model.addSite() }
                    SecondaryButton(title: "Add") { model.addSite() }
                }
                .padding(.top, 2)
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Also close these apps while you're locked")

                HStack(spacing: 10) {
                    ForEach($model.blockedApps) { $app in
                        CheckCard(title: app.name, isOn: $app.isOn, logo: app.logo)
                    }
                    DashedButton(title: "Choose another app…") {
                        // The /Applications picker lands with the app blocker.
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}
