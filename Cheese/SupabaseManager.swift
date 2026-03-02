import SwiftUI
import Supabase

@MainActor
final class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()
    
    private let supabase = SupabaseClient(
        supabaseURL: URL(string: ProcessInfo.processInfo.environment["SUPABASE_URL"] ?? "https://your-project.supabase.co")!,
        supabaseKey: ProcessInfo.processInfo.environment["SUPABASE_ANON_KEY"] ?? ""
    )
    
    @Published var isSignedIn = false
    @Published var currentUserId: UUID?
    
    private init() {}
    
    var client: SupabaseClient { supabase }
    
    func signInAnon() async throws {
        let session = try await supabase.auth.signInAnonymously()
        await MainActor.run {
            isSignedIn = true
            currentUserId = session.user.id
            UserDefaults.standard.set(session.user.id.uuidString, forKey: "cheese_user_id")
        }
    }
    
    func signOut() async throws {
        try await supabase.auth.signOut()
        await MainActor.run {
            isSignedIn = false
            currentUserId = nil
            UserDefaults.standard.removeObject(forKey: "cheese_user_id")
        }
    }
    
    func upsertProfile(id: UUID, email: String?) async throws {
        try await supabase.from("cheese_profiles")
            .upsert(["id": id.uuidString, "email": email as Any, "updated_at": ISO8601DateFormatter().string(from: Date())], onConflict: "id")
            .execute()
    }
    
    func saveShieldSettings(selectedAppTokens: [String], unblockMinutes: Int, payAmountCents: Int) async throws {
        guard let uid = currentUserId else { return }
        try await supabase.from("cheese_shield_settings")
            .upsert([
                "user_id": uid.uuidString,
                "selected_app_tokens": selectedAppTokens,
                "unblock_duration_minutes": unblockMinutes,
                "pay_amount_cents": payAmountCents,
                "updated_at": ISO8601DateFormatter().string(from: Date())
            ] as [String : Any], onConflict: "user_id")
            .execute()
    }
    
    func createUnblockSession(durationMinutes: Int, paymentId: String?) async throws -> UUID {
        guard let uid = currentUserId else { throw NSError(domain: "Supabase", code: -1, userInfo: [NSLocalizedDescriptionKey: "Not signed in"]) }
        let expiresAt = Date().addingTimeInterval(TimeInterval(durationMinutes * 60))
        let row: [String: Any] = [
            "user_id": uid.uuidString,
            "payment_id": paymentId as Any,
            "expires_at": ISO8601DateFormatter().string(from: expiresAt)
        ]
        let response: [CheeseUnblockSession] = try await supabase.from("cheese_unblock_sessions").insert(row).select().execute().value
        return response.first!.id
    }
}

struct CheeseUnblockSession: Codable {
    let id: UUID
    let user_id: UUID
    let payment_id: String?
    let started_at: Date
    let expires_at: Date
    let created_at: Date
}
