import Foundation

struct StatsResponse: Codable {
    let totalSpentCents: Int
    let totalPlatformFeeCents: Int
    let thisWeekCents: Int
    let thisMonthCents: Int
    let unblocksCount: Int
    let savingsGoal: SavingsGoalSummary?
    let savedThisPeriodCents: Int?
    
    struct SavingsGoalSummary: Codable {
        let targetCents: Int
        let period: String
    }
}

struct PaymentRecord: Codable {
    let id: String
    let amount_cents: Int
    let status: String
    let created_at: String
}

struct SavingsGoalResponse: Codable {
    let id: String
    let user_id: String
    let target_cents: Int
    let period: String
    let created_at: String?
    let updated_at: String?
}
