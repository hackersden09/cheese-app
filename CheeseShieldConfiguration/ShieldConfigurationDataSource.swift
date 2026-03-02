import ManagedSettingsUI
import UIKit

/// Customize the shield screen appearance (icon, title, subtitle, button labels).
final class CustomShieldConfigurationDataSource: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: .systemBackground,
            icon: UIImage(systemName: "lock.shield.fill"),
            title: ShieldConfiguration.Label(
                text: "App blocked",
                color: .label
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Pay to unblock for 30 minutes",
                color: .secondaryLabel
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "Pay $1 to unblock",
                color: .white
            ),
            primaryButtonBackground: .systemBlue,
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Not now",
                color: .secondaryLabel
            )
        )
    }
    
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        configuration(shielding: application)
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: .systemBackground,
            icon: UIImage(systemName: "lock.shield.fill"),
            title: ShieldConfiguration.Label(text: "Website blocked", color: .label),
            subtitle: ShieldConfiguration.Label(text: "Pay to unblock", color: .secondaryLabel),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Pay $1 to unblock", color: .white),
            primaryButtonBackground: .systemBlue,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Not now", color: .secondaryLabel)
        )
    }
    
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        configuration(shielding: webDomain)
    }
}
