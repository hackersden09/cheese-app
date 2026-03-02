import FamilyControls
import ManagedSettings
import Foundation

/// Shared store for shielding apps. Use App Group so main app and extensions see the same state.
/// Persists selection via FamilyActivitySelection (use PropertyListEncoder if JSON fails on device).
public final class ShieldStore: ObservableObject {
    public static let shared = ShieldStore()
    
    private let store = ManagedSettingsStore()
    private let appGroup = "group.com.cheese.app"
    
    private var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroup)
    }
    
    private init() {}
    
    // MARK: - Shield state (persisted via FamilyActivitySelection which is Codable)
    
    /// Persisted selection; used to re-apply shield after unblock timer.
    public var activitySelection: FamilyActivitySelection? {
        get {
            guard let data = defaults?.data(forKey: "familyActivitySelection"),
                  let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
                return nil
            }
            return selection
        }
        set {
            if let value = newValue, let data = try? JSONEncoder().encode(value) {
                defaults?.set(data, forKey: "familyActivitySelection")
            } else {
                defaults?.removeObject(forKey: "familyActivitySelection")
            }
            defaults?.synchronize()
            applyShield()
        }
    }
    
    /// Apps currently being shielded. Reads from persisted selection.
    public var shieldedApplicationTokens: Set<ApplicationToken> {
        activitySelection?.applicationTokens ?? []
    }
    
    /// Apply the current selection to the shield (call after loading or when timer expires).
    public func applyShield() {
        guard !isUnblockActive else { return }
        let tokens = activitySelection?.applicationTokens ?? []
        store.shield.applications = tokens.isEmpty ? nil : tokens
    }
    
    /// Clear shield temporarily (e.g. after payment). Does not clear persisted selection.
    public func clearShieldTemporarily() {
        store.shield.applications = nil
    }
    
    /// Re-apply shield from persisted selection (e.g. after unblock timer expires).
    public func reapplyShield() {
        unblockExpiresAt = nil
        applyShield()
    }
    
    // MARK: - Unblock session (timer)
    
    public var unblockExpiresAt: Date? {
        get { defaults?.object(forKey: "unblockExpiresAt") as? Date }
        set {
            defaults?.set(newValue, forKey: "unblockExpiresAt")
            defaults?.synchronize()
        }
    }
    
    @Published public private(set) var unblockSessionExpiresAt: Date?
    
    public var isUnblockActive: Bool {
        guard let exp = unblockExpiresAt else { return false }
        return exp > Date()
    }
    
    /// Start an unblock session for the given duration (minutes).
    public func startUnblockSession(durationMinutes: Int) {
        let exp = Date().addingTimeInterval(TimeInterval(durationMinutes * 60))
        unblockExpiresAt = exp
        unblockSessionExpiresAt = exp
        clearShieldTemporarily()
    }
    
    /// Call periodically to re-block when time is up.
    public func tickUnblockTimer() {
        guard !isUnblockActive else { return }
        unblockExpiresAt = nil
        unblockSessionExpiresAt = nil
        applyShield()
    }
}
