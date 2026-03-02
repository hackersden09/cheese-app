import SwiftUI
import StripePaymentSheet

struct PaymentSheetWrapper: UIViewControllerRepresentable {
    let paymentSheet: PaymentSheet
    let onResult: (PaymentSheetResult) -> Void
    
    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        return vc
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard !context.coordinator.hasPresented else { return }
        context.coordinator.hasPresented = true
        paymentSheet.present(from: uiViewController) { result in
            onResult(result)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    class Coordinator {
        var hasPresented = false
    }
}
