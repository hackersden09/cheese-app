import Foundation
import StripePaymentSheet

@MainActor
final class PaymentSheetViewModel: ObservableObject {
    @Published var paymentSheet: PaymentSheet?
    @Published var isLoading = true
    @Published var errorMessage: String?
    
    private let amountCents: Int
    private let backendURL: URL
    
    init(amountCents: Int, backendURL: URL = Config.backendURL) {
        self.amountCents = amountCents
        self.backendURL = backendURL
    }
    
    private var userIdForBackend: String? {
        UserDefaults.standard.string(forKey: "cheese_user_id")
    }
    
    func preparePaymentSheet() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let (clientSecret, publishableKey) = try await createPaymentIntent()
            var config = PaymentSheet.Configuration()
            config.merchantDisplayName = "Cheese"
            config.allowsDelayedPaymentMethods = false
            
            paymentSheet = PaymentSheet(
                paymentIntentClientSecret: clientSecret,
                configuration: config
            )
            // Set Stripe publishable key before presenting (typically in AppDelegate)
            // StripeAPI.defaultPublishableKey = publishableKey
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func markPaid(unblockMinutes: Int) {
        // Optional: notify backend to record payment and sync
        Task {
            try? await notifyBackendUnblock(minutes: unblockMinutes)
        }
    }
    
    private func createPaymentIntent() async throws -> (clientSecret: String, publishableKey: String) {
        let url = backendURL.appendingPathComponent("create-payment-intent")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "amount_cents": amountCents,
            "currency": "usd",
            "user_id": userIdForBackend as Any
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "PaymentSheet", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
        }
        
        if http.statusCode == 402 {
            let err = (try? JSONSerialization.jsonObject(with: data) as? [String: String])?["message"]
                ?? "An active subscription is required."
            throw NSError(domain: "PaymentSheet", code: 402, userInfo: [NSLocalizedDescriptionKey: err])
        }
        if http.statusCode >= 400 {
            let err = (try? JSONSerialization.jsonObject(with: data) as? [String: String])?["message"]
                ?? (try? JSONSerialization.jsonObject(with: data) as? [String: String])?["error"]
                ?? "Payment setup failed. Please try again."
            throw NSError(domain: "PaymentSheet", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: err])
        }
        
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let clientSecret = json["clientSecret"] as? String,
              let publishableKey = json["publishableKey"] as? String else {
            throw NSError(domain: "PaymentSheet", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response from server"])
        }
        return (clientSecret, publishableKey)
    }
    
    private func notifyBackendUnblock(minutes: Int) async throws {
        let url = backendURL.appendingPathComponent("unblock-session")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = ["duration_minutes": minutes]
        if let uid = userIdForBackend { body["user_id"] = uid }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await URLSession.shared.data(for: request)
    }
}
