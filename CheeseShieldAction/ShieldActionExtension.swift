import ManagedSettings
import UIKit

/// When user taps "Pay $1" on the shield we cannot open the parent app from this extension (Apple limitation).
/// We write a flag to App Group; when the user opens the main app, it shows the payment sheet.
final class ShieldActionExtension: ShieldActionDelegate {
    private let appGroup = "group.com.cheese.app"
    
    override func handle(action: ShieldAction, for activity: ActivityCategoryToken) -> ShieldActionResponse {
        switch action {
        case .primaryButtonPressed:
            requestOpenAppForPayment()
            return .close
        case .secondaryButtonPressed:
            return .close
        @unknown default:
            return .close
        }
    }
    
    override func handle(action: ShieldAction, for application: ApplicationToken) -> ShieldActionResponse {
        switch action {
        case .primaryButtonPressed:
            requestOpenAppForPayment()
            return .close
        case .secondaryButtonPressed:
            return .close
        @unknown default:
            return .close
        }
    }
    
    override func handle(action: ShieldAction, for webDomain: WebDomainToken) -> ShieldActionResponse {
        switch action {
        case .primaryButtonPressed:
            requestOpenAppForPayment()
            return .close
        case .secondaryButtonPressed:
            return .close
        @unknown default:
            return .close
        }
    }
    
    private func requestOpenAppForPayment() {
        UserDefaults(suiteName: appGroup)?.set(true, forKey: "openPayFromShield")
        UserDefaults(suiteName: appGroup)?.synchronize()
    }
}
