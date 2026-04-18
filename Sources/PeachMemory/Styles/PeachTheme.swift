import AppKit
import SwiftUI

struct ScreenThemePalette {
    let accent: Color
    let deepAccent: Color
    let accentSoft: Color
    let backgroundStart: Color
    let backgroundMid: Color
    let backgroundEnd: Color
    let cardFill: Color
    let cardStroke: Color
    let secondaryButtonFill: Color
    let secondaryButtonText: Color
    let shadow: Color

    var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundStart, backgroundMid, backgroundEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct ScreenThemeKey: EnvironmentKey {
    static let defaultValue = AppScreen.dashboard.screenTheme(for: .light)
}

extension EnvironmentValues {
    var screenTheme: ScreenThemePalette {
        get { self[ScreenThemeKey.self] }
        set { self[ScreenThemeKey.self] = newValue }
    }
}

extension AppScreen {
    func screenTheme(for scheme: ColorScheme) -> ScreenThemePalette {
        switch (self, scheme) {
        case (.dashboard, .light):
            return ScreenThemePalette(
                accent: Color(red: 0.51, green: 0.69, blue: 0.58),
                deepAccent: Color(red: 0.31, green: 0.49, blue: 0.39),
                accentSoft: Color(red: 0.88, green: 0.95, blue: 0.90),
                backgroundStart: Color(red: 0.99, green: 0.98, blue: 0.96),
                backgroundMid: Color(red: 0.95, green: 0.98, blue: 0.95),
                backgroundEnd: Color(red: 0.91, green: 0.95, blue: 0.92),
                cardFill: .white.opacity(0.74),
                cardStroke: Color(red: 0.51, green: 0.69, blue: 0.58).opacity(0.18),
                secondaryButtonFill: .white.opacity(0.97),
                secondaryButtonText: Color(red: 0.31, green: 0.49, blue: 0.39),
                shadow: Color(red: 0.31, green: 0.49, blue: 0.39).opacity(0.08)
            )
        case (.dashboard, .dark):
            return ScreenThemePalette(
                accent: Color(red: 0.45, green: 0.66, blue: 0.56),
                deepAccent: Color(red: 0.28, green: 0.41, blue: 0.35),
                accentSoft: Color(red: 0.20, green: 0.28, blue: 0.24),
                backgroundStart: Color(red: 0.10, green: 0.12, blue: 0.11),
                backgroundMid: Color(red: 0.12, green: 0.17, blue: 0.14),
                backgroundEnd: Color(red: 0.16, green: 0.22, blue: 0.18),
                cardFill: Color.white.opacity(0.14),
                cardStroke: Color(red: 0.45, green: 0.66, blue: 0.56).opacity(0.30),
                secondaryButtonFill: Color.white.opacity(0.16),
                secondaryButtonText: Color(red: 0.78, green: 0.90, blue: 0.82),
                shadow: Color.black.opacity(0.30)
            )
        case (.library, .light):
            return ScreenThemePalette(
                accent: Color(red: 0.83, green: 0.54, blue: 0.34),
                deepAccent: Color(red: 0.55, green: 0.36, blue: 0.22),
                accentSoft: Color(red: 0.96, green: 0.90, blue: 0.84),
                backgroundStart: Color(red: 0.99, green: 0.97, blue: 0.95),
                backgroundMid: Color(red: 0.98, green: 0.94, blue: 0.89),
                backgroundEnd: Color(red: 0.95, green: 0.90, blue: 0.84),
                cardFill: .white.opacity(0.76),
                cardStroke: Color(red: 0.83, green: 0.54, blue: 0.34).opacity(0.18),
                secondaryButtonFill: .white.opacity(0.97),
                secondaryButtonText: Color(red: 0.55, green: 0.36, blue: 0.22),
                shadow: Color(red: 0.55, green: 0.36, blue: 0.22).opacity(0.08)
            )
        case (.library, .dark):
            return ScreenThemePalette(
                accent: Color(red: 0.74, green: 0.51, blue: 0.35),
                deepAccent: Color(red: 0.46, green: 0.31, blue: 0.22),
                accentSoft: Color(red: 0.26, green: 0.19, blue: 0.15),
                backgroundStart: Color(red: 0.12, green: 0.10, blue: 0.09),
                backgroundMid: Color(red: 0.18, green: 0.14, blue: 0.11),
                backgroundEnd: Color(red: 0.24, green: 0.18, blue: 0.14),
                cardFill: Color.white.opacity(0.14),
                cardStroke: Color(red: 0.74, green: 0.51, blue: 0.35).opacity(0.30),
                secondaryButtonFill: Color.white.opacity(0.16),
                secondaryButtonText: Color(red: 0.90, green: 0.80, blue: 0.71),
                shadow: Color.black.opacity(0.30)
            )
        case (.quiz, .light):
            return ScreenThemePalette(
                accent: Color(red: 0.40, green: 0.57, blue: 0.90),
                deepAccent: Color(red: 0.23, green: 0.38, blue: 0.74),
                accentSoft: Color(red: 0.88, green: 0.92, blue: 1.00),
                backgroundStart: Color(red: 0.97, green: 0.98, blue: 1.00),
                backgroundMid: Color(red: 0.92, green: 0.95, blue: 1.00),
                backgroundEnd: Color(red: 0.87, green: 0.91, blue: 1.00),
                cardFill: .white.opacity(0.76),
                cardStroke: Color(red: 0.40, green: 0.57, blue: 0.90).opacity(0.18),
                secondaryButtonFill: .white.opacity(0.97),
                secondaryButtonText: Color(red: 0.23, green: 0.38, blue: 0.74),
                shadow: Color(red: 0.23, green: 0.38, blue: 0.74).opacity(0.08)
            )
        case (.quiz, .dark):
            return ScreenThemePalette(
                accent: Color(red: 0.46, green: 0.60, blue: 0.95),
                deepAccent: Color(red: 0.29, green: 0.41, blue: 0.72),
                accentSoft: Color(red: 0.17, green: 0.22, blue: 0.33),
                backgroundStart: Color(red: 0.08, green: 0.10, blue: 0.16),
                backgroundMid: Color(red: 0.10, green: 0.14, blue: 0.24),
                backgroundEnd: Color(red: 0.13, green: 0.18, blue: 0.31),
                cardFill: Color.white.opacity(0.14),
                cardStroke: Color(red: 0.46, green: 0.60, blue: 0.95).opacity(0.30),
                secondaryButtonFill: Color.white.opacity(0.16),
                secondaryButtonText: Color(red: 0.82, green: 0.87, blue: 0.98),
                shadow: Color.black.opacity(0.30)
            )
        case (.notebook, .light):
            return ScreenThemePalette(
                accent: Color(red: 0.44, green: 0.68, blue: 0.78),
                deepAccent: Color(red: 0.28, green: 0.49, blue: 0.59),
                accentSoft: Color(red: 0.88, green: 0.95, blue: 0.97),
                backgroundStart: Color(red: 0.97, green: 0.99, blue: 1.00),
                backgroundMid: Color(red: 0.91, green: 0.97, blue: 0.98),
                backgroundEnd: Color(red: 0.87, green: 0.94, blue: 0.96),
                cardFill: .white.opacity(0.76),
                cardStroke: Color(red: 0.44, green: 0.68, blue: 0.78).opacity(0.18),
                secondaryButtonFill: .white.opacity(0.97),
                secondaryButtonText: Color(red: 0.28, green: 0.49, blue: 0.59),
                shadow: Color(red: 0.28, green: 0.49, blue: 0.59).opacity(0.08)
            )
        case (.notebook, .dark):
            return ScreenThemePalette(
                accent: Color(red: 0.43, green: 0.67, blue: 0.76),
                deepAccent: Color(red: 0.27, green: 0.45, blue: 0.53),
                accentSoft: Color(red: 0.16, green: 0.24, blue: 0.28),
                backgroundStart: Color(red: 0.08, green: 0.12, blue: 0.14),
                backgroundMid: Color(red: 0.10, green: 0.17, blue: 0.20),
                backgroundEnd: Color(red: 0.13, green: 0.21, blue: 0.25),
                cardFill: Color.white.opacity(0.14),
                cardStroke: Color(red: 0.43, green: 0.67, blue: 0.76).opacity(0.30),
                secondaryButtonFill: Color.white.opacity(0.16),
                secondaryButtonText: Color(red: 0.79, green: 0.90, blue: 0.93),
                shadow: Color.black.opacity(0.30)
            )
        case (.settings, .light):
            return ScreenThemePalette(
                accent: Color(red: 0.84, green: 0.49, blue: 0.61),
                deepAccent: Color(red: 0.63, green: 0.30, blue: 0.44),
                accentSoft: Color(red: 0.98, green: 0.89, blue: 0.92),
                backgroundStart: Color(red: 0.99, green: 0.96, blue: 0.97),
                backgroundMid: Color(red: 0.98, green: 0.92, blue: 0.94),
                backgroundEnd: Color(red: 0.96, green: 0.88, blue: 0.91),
                cardFill: .white.opacity(0.76),
                cardStroke: Color(red: 0.84, green: 0.49, blue: 0.61).opacity(0.18),
                secondaryButtonFill: .white.opacity(0.97),
                secondaryButtonText: Color(red: 0.63, green: 0.30, blue: 0.44),
                shadow: Color(red: 0.63, green: 0.30, blue: 0.44).opacity(0.08)
            )
        case (.settings, .dark):
            return ScreenThemePalette(
                accent: Color(red: 0.80, green: 0.50, blue: 0.64),
                deepAccent: Color(red: 0.53, green: 0.31, blue: 0.43),
                accentSoft: Color(red: 0.25, green: 0.17, blue: 0.22),
                backgroundStart: Color(red: 0.12, green: 0.08, blue: 0.11),
                backgroundMid: Color(red: 0.18, green: 0.11, blue: 0.15),
                backgroundEnd: Color(red: 0.24, green: 0.14, blue: 0.19),
                cardFill: Color.white.opacity(0.14),
                cardStroke: Color(red: 0.80, green: 0.50, blue: 0.64).opacity(0.30),
                secondaryButtonFill: Color.white.opacity(0.16),
                secondaryButtonText: Color(red: 0.95, green: 0.81, blue: 0.87),
                shadow: Color.black.opacity(0.30)
            )
        @unknown default:
            return AppScreen.dashboard.screenTheme(for: .light)
        }
    }
}

enum PeachTheme {
    static let apricot = Color(red: 0.988, green: 0.902, blue: 0.812)
    static let cream = Color(red: 0.998, green: 0.976, blue: 0.953)
    static let orange = Color(red: 0.949, green: 0.553, blue: 0.286)
    static let deepOrange = Color(red: 0.859, green: 0.412, blue: 0.180)

    static let text = Color(
        nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(calibratedRed: 0.98, green: 0.96, blue: 0.94, alpha: 1)
                : NSColor(calibratedRed: 0.353, green: 0.220, blue: 0.141, alpha: 1)
        }
    )

    static let softText = Color(
        nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(calibratedRed: 0.90, green: 0.87, blue: 0.84, alpha: 1)
                : NSColor(calibratedRed: 0.522, green: 0.376, blue: 0.282, alpha: 1)
        }
    )

    static let success = Color(red: 0.290, green: 0.659, blue: 0.482)
    static let danger = Color(red: 0.792, green: 0.322, blue: 0.271)

    static let screenBackground = LinearGradient(
        colors: [
            cream,
            Color(red: 1.0, green: 0.957, blue: 0.914),
            apricot.opacity(0.88)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct PeachCardModifier: ViewModifier {
    @Environment(\.screenTheme) private var screenTheme

    func body(content: Content) -> some View {
        content
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(screenTheme.cardFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
            .shadow(color: screenTheme.shadow, radius: 22, x: 0, y: 12)
    }
}

struct PeachPrimaryButtonStyle: ButtonStyle {
    @Environment(\.screenTheme) private var screenTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [screenTheme.accent, screenTheme.deepAccent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}

struct PeachSecondaryButtonStyle: ButtonStyle {
    @Environment(\.screenTheme) private var screenTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(screenTheme.secondaryButtonText)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(screenTheme.secondaryButtonFill.opacity(configuration.isPressed ? 0.90 : 1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
    }
}

struct PeachInputModifier: ViewModifier {
    @Environment(\.screenTheme) private var screenTheme

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(screenTheme.secondaryButtonFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PeachTheme.softText)

            Text(value)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(PeachTheme.softText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(PeachCardModifier())
    }
}

struct StatusBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.14))
            )
    }
}

extension View {
    func peachCard() -> some View {
        modifier(PeachCardModifier())
    }

    func peachInputSurface() -> some View {
        modifier(PeachInputModifier())
    }
}
