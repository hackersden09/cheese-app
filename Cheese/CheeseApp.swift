import SwiftUI
import FamilyControls

@main
struct CheeseApp: App {
    @StateObject private var authManager = AuthorizationManager.shared
    @StateObject private var shieldStore = ShieldStore.shared
    
    init() {
        if let key = Config.stripePublishableKey, !key.isEmpty {
            // StripePaymentSheet / StripeAPI.defaultPublishableKey when you add the SDK
            // StripeAPI.defaultPublishableKey = key
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
                .environmentObject(shieldStore)
                .onAppear {
                    ShieldStore.shared.tickUnblockTimer()
                }
        }
    }
}
