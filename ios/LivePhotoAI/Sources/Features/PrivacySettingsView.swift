import SwiftUI

struct PrivacySettingsView: View {
    @Binding var hasAcceptedAIUse: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("AI processing") {
                    Text("Selected photos and prompts are sent to Google AI through Live Photo AI's Vercel-hosted service only when you request a generation.")
                    Text("Google's paid API does not use this content to train its models, but may retain it temporarily for safety and abuse prevention.")
                }

                Section("Legal") {
                    Link("Privacy Policy", destination: LegalLinks.privacy)
                    Link("Terms of Use", destination: LegalLinks.terms)
                }

                Section {
                    Button("Withdraw AI Consent", role: .destructive) {
                        hasAcceptedAIUse = false
                        dismiss()
                    }
                } footer: {
                    Text("Withdrawing consent disables generation until you review and accept the disclosure again.")
                }
            }
            .navigationTitle("Privacy & AI")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
