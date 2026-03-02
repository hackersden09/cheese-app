import SwiftUI

struct DashboardView: View {
    @StateObject private var statsService = StatsService()
    @State private var currentUserId: String? = nil
    @State private var showSavingsGoalSheet = false
    @State private var savingsTargetDollars = ""
    @State private var savingsPeriod: String = "month"
    
    var body: some View {
        List {
            Section("Overview") {
                if statsService.isLoading && statsService.stats == nil {
                    ProgressView()
                } else if let stats = statsService.stats {
                    Label("Total spent", systemImage: "dollarsign.circle.fill")
                    Text(formatCents(stats.totalSpentCents))
                        .font(.title2.monospacedDigit())
                    
                    Label("This week", systemImage: "calendar")
                    Text(formatCents(stats.thisWeekCents))
                        .font(.title3.monospacedDigit())
                    
                    Label("Unblocks", systemImage: "shield.slash.fill")
                    Text("\(stats.unblocksCount)")
                        .font(.title3.monospacedDigit())
                }
                if let err = statsService.errorMessage {
                    Text(err)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            
            Section("Savings goal") {
                if let goal = statsService.savingsGoal {
                    HStack {
                        Text("Target")
                        Spacer()
                        Text("$\(goal.target_cents / 100) / \(goal.period)")
                            .foregroundStyle(.secondary)
                    }
                    if let saved = statsService.stats?.savedThisPeriodCents {
                        HStack {
                            Text("Saved this \(goal.period)")
                            Spacer()
                            Text(formatCents(saved))
                                .foregroundStyle(saved >= 0 ? .green : .red)
                        }
                    }
                    if let stats = statsService.stats, let target = stats.savingsGoal {
                        let spent = target.period == "week" ? stats.thisWeekCents : stats.thisMonthCents
                        ProgressView(value: min(1, Double(spent) / Double(max(1, target.targetCents))))
                            .tint(spent <= target.targetCents ? .green : .orange)
                    }
                } else {
                    Text("Set a spending limit to track savings.")
                        .foregroundStyle(.secondary)
                }
                Button("Set savings goal") {
                    showSavingsGoalSheet = true
                }
            }
            
            Section("Recent payments") {
                if statsService.payments.isEmpty && !statsService.isLoading {
                    Text("No payments yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(statsService.payments, id: \.id) { p in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(formatCents(p.amount_cents))
                                    .font(.headline.monospacedDigit())
                                if let date = isoDate(p.created_at) {
                                    Text(date, style: .date)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(p.status)
                                .font(.caption)
                                .foregroundStyle(p.status == "succeeded" ? .green : .secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Dashboard")
        .refreshable {
            await refresh()
        }
        .sheet(isPresented: $showSavingsGoalSheet) {
            savingsGoalSheet
        }
        .onAppear {
            currentUserId = UserDefaults.standard.string(forKey: "cheese_user_id")
            Task { await refresh() }
        }
    }
    
    private var savingsGoalSheet: some View {
        NavigationStack {
            Form {
                TextField("Target (e.g. 50 for $50)", text: $savingsTargetDollars)
                    .keyboardType(.decimalPad)
                Picker("Period", selection: $savingsPeriod) {
                    Text("Week").tag("week")
                    Text("Month").tag("month")
                }
                .pickerStyle(.segmented)
            }
            .navigationTitle("Savings goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showSavingsGoalSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            await saveSavingsGoal()
                            showSavingsGoalSheet = false
                        }
                    }
                    .disabled(savingsTargetDollars.isEmpty)
                }
            }
        }
    }
    
    private func refresh() async {
        await statsService.fetchStats(userId: currentUserId)
        await statsService.fetchPayments(userId: currentUserId)
        await statsService.fetchSavingsGoal(userId: currentUserId)
    }
    
    private func saveSavingsGoal() async {
        guard let uid = currentUserId,
              let dollars = Int(savingsTargetDollars),
              dollars > 0 else { return }
        try? await statsService.setSavingsGoal(userId: uid, targetCents: dollars * 100, period: savingsPeriod)
        await statsService.fetchSavingsGoal(userId: currentUserId)
        await statsService.fetchStats(userId: currentUserId)
    }
    
    private func formatCents(_ cents: Int) -> String {
        let d = Double(cents) / 100
        return String(format: "$%.2f", d)
    }
    
    private func isoDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }
}

#Preview {
    NavigationStack {
        DashboardView()
    }
}
