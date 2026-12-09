import SwiftUI

// The alert: the screen dims and a panel fades in — its title in the serif,
// the message, and one or two buttons side by side, the default one saffron.

/// One button of an alert. The default one (the right-hand one) wears the
/// lighter bezel.
struct AlertButton {
    let title: String
    var isDefault = false
    var action: () -> Void = {}
}

/// The app's one alert at a time, shown by `AlertHost` at the root.
@MainActor
final class Alerts: ObservableObject {
    static let shared = Alerts()

    struct Alert: Identifiable {
        let id = UUID()
        let title: String
        let message: String?
        let buttons: [AlertButton]
    }

    @Published private(set) var current: Alert?

    func show(_ title: String, message: String? = nil,
              _ buttons: [AlertButton] = [AlertButton(title: String(localized: "OK"), isDefault: true)]) {
        withAnimation(.easeOut(duration: 0.2)) {
            current = Alert(title: title, message: message, buttons: buttons)
        }
    }

    func dismiss() {
        withAnimation(.easeIn(duration: 0.2)) { current = nil }
    }
}

/// Hosts the alert over the whole window. Attach once, at the root.
struct AlertHost: View {
    @ObservedObject private var alerts = Alerts.shared

    var body: some View {
        ZStack {
            if let alert = alerts.current {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    // Taps don't reach the screen below; an alert must be answered.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .transition(.opacity)
                AlertPanel(alert: alert) { button in
                    alerts.dismiss()
                    button.action()
                }
                .id(alert.id)
                .transition(.opacity)
            }
        }
    }
}

private struct AlertPanel: View {
    let alert: Alerts.Alert
    let finish: (AlertButton) -> Void

    @State private var scale: CGFloat = 0.94

    var body: some View {
        VStack(spacing: 0) {
            Text(alert.title)
                .font(.serif(17, relativeTo: .headline))
                .foregroundStyle(Palette.text)
            if let message = alert.message {
                Text(message)
                    .font(.app(.callout))
                    .foregroundStyle(Palette.detailText)
                    .padding(.top, 8)
            }
            HStack(spacing: 10) {
                ForEach(alert.buttons.indices, id: \.self) { i in
                    let button = alert.buttons[i]
                    Button(button.title) { finish(button) }
                        .buttonStyle(AlertButtonStyle(isDefault: button.isDefault))
                }
            }
            .padding(.top, 20)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .frame(width: 290)
        .background {
            Palette.panel
                .overlay { Rectangle().strokeBorder(Palette.goldLine, lineWidth: 1) }
        }
        .shadow(color: .black.opacity(0.4), radius: 30, y: 12)
        .scaleEffect(scale)
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { scale = 1 }
        }
        .accessibilityAddTraits(.isModal)
    }
}

/// The alert's buttons: saffron for the default one, a gold outline otherwise.
private struct AlertButtonStyle: ButtonStyle {
    let isDefault: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.helvetica(16, weight: .semibold))
            .foregroundStyle(isDefault ? Palette.onSaffron : Palette.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                if isDefault {
                    RoundedRectangle(cornerRadius: 2).fill(Palette.saffron)
                } else {
                    RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.goldLine, lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}
