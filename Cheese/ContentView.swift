import SwiftUI
import FamilyControls
import ManagedSettings

struct ContentView: View {
    @EnvironmentObject var authManager: AuthorizationManager
    @EnvironmentObject var shieldStore: ShieldStore
    @State private var showPicker = false
    @State private var selection: FamilyActivitySelection?
    @State private var showPayment = false
    @State private var unblockMinutes = 30
    @State private var payAmountCents = 100
    @State private var timerSubscription: Timer?
    
    private let appGroup = "group.com.cheese.app"
    private var groupDefaults: UserDefaults? { UserDefaults(suiteName: appGroup) }
    
    var body: some View {
        NavigationStack {
            List {
                Section("Screen Time permission") {
                    if authManager.isAuthorized {
                        Label("Authorized", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Request access") {
                            Task {
                                try? await authManager.requestAuthorization()
                            }
                        }
                    }
                }
                
                Section("Apps to block") {
                    Button {
                        showPicker = true
                    } label: {
                        Label("Select apps to shield", systemImage: "app.badge.fill")
                    }
                    .familyActivityPicker(
                        isPresented: $showPicker,
                        selection: $selection
                    )
                    
                    if let sel = selection, !sel.applicationTokens.isEmpty {
                        Text("\(sel.applicationTokens.count) app(s) selected")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section("Apply shield") {
                    Button(role: .destructive) {
                        applyShield()
                    } label: {
                        Label("Block selected apps", systemImage: "shield.fill")
                    }
                    .disabled(selection?.applicationTokens.isEmpty ?? true)
                    
                    Button {
                        clearShield()
                    } label: {
                        Label("Unblock all (temporary)", systemImage: "shield.slash")
                    }
                }
                
                if shieldStore.isUnblockActive, let exp = shieldStore.unblockExpiresAt {
                    Section("Unblock session") {
                        Label("Unblocked until \(exp.formatted(date: .abbreviated, time: .shortened))", systemImage: "clock")
                        Text("Apps will re-block automatically.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section("Pay to unblock") {
                    Stepper("Unblock duration: \(unblockMinutes) min", value: $unblockMinutes, in: 5...120, step: 5)
                    Stepper("Amount: $\(payAmountCents / 100)", value: $payAmountCents, in: 100...500, step: 100)
                    Button {
                        showPayment = true
                    } label: {
                        Label("Pay $\(payAmountCents / 100) to unblock \(unblockMinutes) min", systemImage: "creditcard.fill")
                    }
                }
            }
            .navigationTitle("Cheese")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        NavigationLink { DashboardView() } label: { Label("Dashboard", systemImage: "chart.bar") }
                        NavigationLink { HowItWorksView() } label: { Label("How it works", systemImage: "questionmark.circle") }
                    } label: {
                        Image(systemName: "line.3.horizontal.circle")
                    }
                }
            }
            .onChange(of: selection) { _, newValue in
                if let sel = newValue {
                    shieldStore.activitySelection = sel
                }
            }
            .onAppear {
                selection = shieldStore.activitySelection
                startTimerTick()
                checkOpenPayFromShield()
            }
            .sheet(isPresented: $showPayment) {
                PaymentSheetView(
                    amountCents: payAmountCents,
                    unblockMinutes: unblockMinutes,
                    onSuccess: {
                        showPayment = false
                        shieldStore.startUnblockSession(durationMinutes: unblockMinutes)
                    },
                    onDismiss: { showPayment = false }
                )
            }
        }
    }
    
    private func applyShield() {
        if let sel = selection {
            shieldStore.activitySelection = sel
        }
        shieldStore.applyShield()
    }
    
    private func clearShield() {
        shieldStore.clearShieldTemporarily()
    }
    
    private func startTimerTick() {
        timerSubscription?.invalidate()
        timerSubscription = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            shieldStore.tickUnblockTimer()
        }
        RunLoop.main.add(timerSubscription!, forMode: .common)
    }
    
    /// When user tapped "Pay" on the shield, they had to open the app manually; show payment sheet.
    private func checkOpenPayFromShield() {
        guard groupDefaults?.bool(forKey: "openPayFromShield") == true else { return }
        groupDefaults?.set(false, forKey: "openPayFromShield")
        groupDefaults?.synchronize()
        showPayment = true
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthorizationManager.shared)
        .environmentObject(ShieldStore.shared)
}
