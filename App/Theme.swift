import SwiftUI
import UIKit

/// Original 4akhis palette. Adaptive colors follow the system appearance and contrast setting.
enum Theme {
    static let forest = Color(red: 0.055, green: 0.19, blue: 0.16)
    static let gold = Color(red: 0.96, green: 0.81, blue: 0.51)
    static let cream = Color(red: 0.98, green: 0.96, blue: 0.92)

    static let background = adaptive(light: 0xF5F5F0, dark: 0x0C211B)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x18352B)
    static let foreground = Color(uiColor: .label)
    static let muted = Color(uiColor: .secondaryLabel)
    static let accent = adaptive(light: 0x805B1E, dark: 0xEFD092,
                                 contrastLight: 0x093D30, contrastDark: 0xF5E3B8)
    static let onAccent = adaptive(light: 0xFFFFFF, dark: 0x10251E)
    static let line = Color(uiColor: .separator).opacity(0.35)
    static let radius: CGFloat = 22

    private static func adaptive(light: UInt32, dark: UInt32,
                                 contrastLight: UInt32? = nil, contrastDark: UInt32? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let high = traits.accessibilityContrast == .high
            let rgb = isDark ? (high ? contrastDark ?? dark : dark) : (high ? contrastLight ?? light : light)
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

/// Restrained, local motion. Navigation, sheets, lists and tab bars retain system behavior.
enum Motion {
    static let press = Animation.spring(response: 0.24, dampingFraction: 0.88)
    static let standard = Animation.spring(response: 0.34, dampingFraction: 0.86)
    static let fade = Animation.easeInOut(duration: 0.16)
    static func animation(reduced: Bool) -> Animation? { reduced ? nil : standard }
    static func reveal(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .offset(y: 8))
    }
}

/// Haptics only for explicit, meaningful interactions. No audio or vibration loop.
/// The user can disable app-provided feedback; system controls retain their native behavior.
@MainActor enum Haptics {
    static let preferenceKey = "hapticsEnabled"
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let impactGenerator = UIImpactFeedbackGenerator(style: .soft)
    private static let notificationGenerator = UINotificationFeedbackGenerator()
    private static var enabled: Bool {
        UserDefaults.standard.object(forKey: preferenceKey) == nil || UserDefaults.standard.bool(forKey: preferenceKey)
    }
    static func selection() {
        guard enabled else { return }
        selectionGenerator.selectionChanged()
    }
    static func soft() {
        guard enabled else { return }
        impactGenerator.impactOccurred()
    }
    static func success() {
        guard enabled else { return }
        notificationGenerator.notificationOccurred(.success)
    }
    static func warning() {
        guard enabled else { return }
        notificationGenerator.notificationOccurred(.warning)
    }
}

struct TactileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : Motion.press, value: configuration.isPressed)
    }
}

struct Panel<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.accent.opacity(0.20), lineWidth: 0.8).allowsHitTesting(false) }
    }
}

struct Screen<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(.horizontal, 20).padding(.vertical, 16)
                .frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.foreground)
        .scrollBounceBehavior(.basedOnSize)
    }
}

struct GoldButton: View {
    let title: String
    let icon: String
    var destructive = false
    let action: () -> Void
    var body: some View {
        Button(role: destructive ? .destructive : nil, action: action) {
            Label(title, systemImage: icon)
                .font(.headline).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 50)
                .padding(.horizontal, 16).padding(.vertical, 4)
                .foregroundStyle(destructive ? Color.white : Theme.onAccent)
                .background(destructive ? Color(red: 0.66, green: 0.12, blue: 0.17) : Theme.accent,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }.buttonStyle(TactileButtonStyle())
    }
}

struct SectionHeading: View {
    let title: String
    var body: some View { Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader) }
}
