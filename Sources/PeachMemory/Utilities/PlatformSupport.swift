import SwiftUI

#if canImport(AppKit)
import AppKit
typealias PlatformNativeColor = NSColor
#elseif canImport(UIKit)
import UIKit
typealias PlatformNativeColor = UIColor
#endif

enum PlatformSupport {
    static var isTouchPlatform: Bool {
        #if os(iOS)
        return true
        #else
        return false
        #endif
    }

    static var clipboardString: String? {
        #if canImport(UIKit)
        return UIPasteboard.general.string
        #elseif canImport(AppKit)
        return NSPasteboard.general.string(forType: .string)
        #else
        return nil
        #endif
    }

    static func dismissKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

private struct UsesNarrowLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var usesNarrowLayout: Bool {
        get { self[UsesNarrowLayoutKey.self] }
        set { self[UsesNarrowLayoutKey.self] = newValue }
    }
}

extension View {
    @ViewBuilder
    func platformHelp(_ text: String) -> some View {
        #if os(macOS)
        self.help(text)
        #else
        self
        #endif
    }

    @ViewBuilder
    func peachTabBarBackground(_ theme: ScreenThemePalette) -> some View {
        #if os(iOS)
        self
            .toolbarBackground(theme.backgroundEnd, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func peachTabBarHidden(_ isHidden: Bool) -> some View {
        #if os(iOS)
        self.toolbar(isHidden ? .hidden : .visible, for: .tabBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func peachScrollDismissesKeyboard() -> some View {
        #if os(iOS)
        self.scrollDismissesKeyboard(.interactively)
        #else
        self
        #endif
    }

    @ViewBuilder
    func peachKeyboardDoneButton() -> some View {
        #if os(iOS)
        self.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("완료") {
                    PlatformSupport.dismissKeyboard()
                }
            }
        }
        #else
        self
        #endif
    }
}

extension Color {
    static func platformAdaptive(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double)
    ) -> Color {
        #if canImport(AppKit)
        return Color(
            nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                let components = isDark ? dark : light
                return NSColor(
                    calibratedRed: components.red,
                    green: components.green,
                    blue: components.blue,
                    alpha: 1
                )
            }
        )
        #elseif canImport(UIKit)
        return Color(
            uiColor: UIColor { traits in
                let components = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(
                    red: components.red,
                    green: components.green,
                    blue: components.blue,
                    alpha: 1
                )
            }
        )
        #else
        return Color(
            red: light.red,
            green: light.green,
            blue: light.blue
        )
        #endif
    }
}
