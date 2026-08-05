import SwiftUI

@main
struct LivePhotoAIApp: App {
    @State private var credits = CreditStore()

    var body: some Scene {
        WindowGroup {
            GenerationView()
                .environment(credits)
                .task { await credits.loadProduct() }
        }
    }
}
