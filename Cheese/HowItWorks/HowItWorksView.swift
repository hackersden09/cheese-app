import SwiftUI

struct HowItWorksView: View {
    var body: some View {
        List {
            Section {
                stepRow(number: 1, title: "Choose apps to block", detail: "Select the apps you want to put behind a paywall (e.g. social media, games).")
                stepRow(number: 2, title: "Block selected apps", detail: "Tap \"Block selected apps\". When you open those apps, a shield screen will appear instead.")
                stepRow(number: 3, title: "Pay to unblock", detail: "On the shield, tap \"Pay $1 to unblock\" (or your set amount). Open the Cheese app to complete payment with Stripe.")
                stepRow(number: 4, title: "Temporary access", detail: "After payment, apps stay unblocked for the duration you chose (e.g. 30 minutes). Then they're blocked again automatically.")
            } header: {
                Text("How Cheese works")
            }
            
            Section {
                Label("You can change the unblock duration and pay amount in the main screen.", systemImage: "slider.horizontal.3")
                Label("Use the Dashboard to see spending and set a savings goal.", systemImage: "chart.bar.fill")
            } header: {
                Text("Tips")
            }
        }
        .navigationTitle("How it works")
    }
    
    private func stepRow(number: Int, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("\(number)")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(.blue))
                Text(title)
                    .font(.headline)
            }
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        HowItWorksView()
    }
}
