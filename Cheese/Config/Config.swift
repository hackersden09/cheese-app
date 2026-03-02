import Foundation

enum Config {
    static var backendURL: URL {
        guard let urlString = Bundle.main.object(forInfoDictionaryKey: "CHEESE_BACKEND_URL") as? String,
              let url = URL(string: urlString),
              !urlString.isEmpty,
              urlString != "https://your-backend.herokuapp.com" else {
            return URL(string: "https://your-backend.herokuapp.com")!
        }
        return url
    }
    
    /// True if backend URL has been set to a real host (not placeholder).
    static var isBackendConfigured: Bool {
        let urlString = Bundle.main.object(forInfoDictionaryKey: "CHEESE_BACKEND_URL") as? String ?? ""
        return !urlString.isEmpty && !urlString.contains("your-backend")
    }
    
    static var stripePublishableKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "STRIPE_PUBLISHABLE_KEY") as? String
        return key.flatMap { $0.isEmpty ? nil : $0 }
    }
}
