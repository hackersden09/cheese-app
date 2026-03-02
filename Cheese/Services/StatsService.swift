import Foundation

@MainActor
final class StatsService: ObservableObject {
    @Published var stats: StatsResponse?
    @Published var payments: [PaymentRecord] = []
    @Published var savingsGoal: SavingsGoalResponse?
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let baseURL: URL
    
    init(baseURL: URL = Config.backendURL) {
        self.baseURL = baseURL
    }
    
    /// Requires a user_id (e.g. from Supabase auth or anonymous). Pass nil to skip API and clear.
    func fetchStats(userId: String?) async {
        guard let userId = userId else {
            stats = nil
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var comp = URLComponents(url: baseURL.appendingPathComponent("stats"), resolvingAgainstBaseURL: false)!
            comp.queryItems = [URLQueryItem(name: "user_id", value: userId)]
            let (data, _) = try await URLSession.shared.data(from: comp.url!)
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            stats = try decoder.decode(StatsResponse.self, from: data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchPayments(userId: String?, limit: Int = 20) async {
        guard let userId = userId else {
            payments = []
            return
        }
        do {
            var comp = URLComponents(url: baseURL.appendingPathComponent("payments"), resolvingAgainstBaseURL: false)!
            comp.queryItems = [
                URLQueryItem(name: "user_id", value: userId),
                URLQueryItem(name: "limit", value: String(limit))
            ]
            let (data, _) = try await URLSession.shared.data(from: comp.url!)
            payments = (try? JSONDecoder().decode([PaymentRecord].self, from: data)) ?? []
        } catch {
            payments = []
        }
    }
    
    func fetchSavingsGoal(userId: String?) async {
        guard let userId = userId else {
            savingsGoal = nil
            return
        }
        do {
            var comp = URLComponents(url: baseURL.appendingPathComponent("savings-goal"), resolvingAgainstBaseURL: false)!
            comp.queryItems = [URLQueryItem(name: "user_id", value: userId)]
            let (data, _) = try await URLSession.shared.data(from: comp.url!)
            let decoded = try? JSONDecoder().decode(SavingsGoalResponse.self, from: data)
            savingsGoal = decoded
        } catch {
            savingsGoal = nil
        }
    }
    
    func setSavingsGoal(userId: String?, targetCents: Int, period: String) async throws {
        guard let userId = userId else { return }
        var request = URLRequest(url: baseURL.appendingPathComponent("savings-goal"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["user_id": userId, "target_cents": targetCents, "period": period])
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            let err = (try? JSONDecoder().decode([String: String].self, from: data))?["error"] ?? "Failed to set goal"
            throw NSError(domain: "StatsService", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: err])
        }
        savingsGoal = try? JSONDecoder().decode(SavingsGoalResponse.self, from: data)
    }
}
