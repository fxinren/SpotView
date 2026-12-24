import Foundation
import SwiftUI

/// Manages runtime language switching without requiring an app restart.
final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    private static let languageKey = "language"

    @Published private(set) var language: String
    private var activeBundle: Bundle

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.languageKey) ?? "system"
        // Migrate legacy "zh" value to "zh-Hans"
        let normalized = saved == "zh" ? "zh-Hans" : saved
        self.language = normalized
        self.activeBundle = Self.resolveBundle(for: normalized)
    }

    func setLanguage(_ newLanguage: String) {
        let normalized = newLanguage == "zh" ? "zh-Hans" : newLanguage
        guard normalized != language else { return }

        UserDefaults.standard.set(normalized, forKey: Self.languageKey)
        activeBundle = Self.resolveBundle(for: normalized)
        language = normalized
        NotificationCenter.default.post(name: .languageDidChange, object: nil)
    }

    func localizedString(for key: String) -> String {
        activeBundle.localizedString(forKey: key, value: nil, table: nil)
    }

    private static func resolveBundle(for language: String) -> Bundle {
        if language == "system" {
            return .main
        }
        if let path = Bundle.main.path(forResource: language, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        return .main
    }
}

/// Shorthand helper for runtime-switchable localized strings.
func L(_ key: String) -> String {
    LocalizationManager.shared.localizedString(for: key)
}
