import SwiftUI

@main
struct LivePhotoAIApp: App {
    @AppStorage("hasAcceptedAIUse") private var hasAcceptedAIUse = false
    @State private var credits = CreditStore()

    var body: some Scene {
        WindowGroup {
            Group {
                if hasAcceptedAIUse {
                    GenerationView(hasAcceptedAIUse: $hasAcceptedAIUse)
                } else {
                    AIConsentView(hasAcceptedAIUse: $hasAcceptedAIUse)
                }
            }
            .environment(credits)
            .task { await credits.loadProduct() }
        }
    }
}
