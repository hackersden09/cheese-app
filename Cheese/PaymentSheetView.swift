import SwiftUI
import StripePaymentSheet

struct PaymentSheetView: View {
    let amountCents: Int
    let unblockMinutes: Int
    let onSuccess: () -> Void
    let onDismiss: () -> Void
    
    @StateObject private var viewModel: PaymentSheetViewModel
    
    init(amountCents: Int, unblockMinutes: Int, onSuccess: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        self.amountCents = amountCents
        self.unblockMinutes = unblockMinutes
        self.onSuccess = onSuccess
        self.onDismiss = onDismiss
        _viewModel = StateObject(wrappedValue: PaymentSheetViewModel(amountCents: amountCents))
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if !Config.isBackendConfigured {
                    VStack(spacing: 12) {
                        Image(systemName: "wrench.and.screwdriver")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Payments not configured")
                            .font(.headline)
                        Text("Set CHEESE_BACKEND_URL and STRIPE_PUBLISHABLE_KEY in Info.plist to enable payments.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
                    .padding()
                } else if viewModel.isLoading {
                    ProgressView("Preparing payment…")
                } else if let sheet = viewModel.paymentSheet {
                    PaymentSheetWrapper(
                        paymentSheet: sheet,
                        onResult: { result in
                            switch result {
                            case .completed:
                                viewModel.markPaid(unblockMinutes: unblockMinutes)
                                onSuccess()
                            case .canceled:
                                onDismiss()
                            case .failed(let error):
                                viewModel.errorMessage = error.localizedDescription
                            }
                        }
                    )
                } else if let error = viewModel.errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                        Text(error)
                            .multilineTextAlignment(.center)
                            .padding()
                        Button("Try again") {
                            Task { await viewModel.preparePaymentSheet() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                }
            }
            .navigationTitle("Pay to unblock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
            }
        }
        .task {
            guard Config.isBackendConfigured else { return }
            await viewModel.preparePaymentSheet()
        }
    }
}
