import SwiftUI

struct AIConsentView: View {
    @Binding var hasAcceptedAIUse: Bool
    @State private var isAdult = false
    @State private var permitsAIProcessing = false
    @State private var acceptsUseRules = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "livephoto")
                            .font(.system(size: 46))
                            .foregroundStyle(.tint)
                        Text("Before you create")
                            .font(.largeTitle.bold())
                        Text("Review and agree before sending photos to Google AI.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 16) {
                        consentToggle(
                            "I am 18 or older.",
                            isOn: $isAdult
                        )
                        consentToggle(
                            "I consent to sending my selected photo and prompts to Google AI through Live Photo AI so it can generate my result.",
                            isOn: $permitsAIProcessing
                        )
                        consentToggle(
                            "I have permission to use the people and content shown, and I will not create deceptive, sexual, illegal, or harmful content.",
                            isOn: $acceptsUseRules
                        )
                    }
                    .padding()
                    .background(.background, in: RoundedRectangle(cornerRadius: 20))

                    Text("Google does not use content sent through its paid API to train its models, but may retain it temporarily for safety and abuse prevention. You can withdraw consent later in Privacy & AI.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 18) {
                        Link("Privacy Policy", destination: LegalLinks.privacy)
                        Link("Terms of Use", destination: LegalLinks.terms)
                    }
                    .font(.footnote.weight(.semibold))

                    Button("Agree & Continue") {
                        hasAcceptedAIUse = true
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .disabled(!isAdult || !permitsAIProcessing || !acceptsUseRules)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
        }
    }

    private func consentToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.switch)
    }
}

enum LegalLinks {
    static let privacy = URL(string: "https://live-photo-ai.vercel.app/privacy")!
    static let terms = URL(string: "https://live-photo-ai.vercel.app/terms")!
}
