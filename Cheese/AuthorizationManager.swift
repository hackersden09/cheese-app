import FamilyControls
import Foundation

@available(iOS 15.0, *)
public final class AuthorizationManager: ObservableObject {
    public static let shared = AuthorizationManager()
    let center = AuthorizationCenter.shared
    
    @Published public private(set) var isAuthorized = false
    
    private init() {
        isAuthorized = center.authorizationStatus == .approved
    }
    
    public func requestAuthorization() async throws {
        try await center.requestAuthorization(for: .individual)
        await MainActor.run {
            isAuthorized = center.authorizationStatus == .approved
        }
    }
    
    public var authorizationStatus: AuthorizationStatus {
        center.authorizationStatus
    }
}
