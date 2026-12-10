import SwiftUI

// The app's language, switched in place.
//
// iOS loads an app's language once, at launch. To switch without a restart,
// `String(localized:)` reads from the chosen language's .lproj (the overload
// below), SwiftUI's `Text` follows the locale it's given, and the root is
// drawn afresh. The choice is also saved as the app's language, so the next
// launch starts in it.

/// The language the app speaks, observable so the root redraws on a change.
@MainActor
final class LanguageStore: ObservableObject {
    static let shared = LanguageStore()

    @Published private(set) var language: AppLanguage

    /// The same, readable off the main actor (formatting a date anywhere).
    nonisolated(unsafe) fileprivate(set) static var current = AppLanguage.launched

    private init() {
        language = Self.current
    }

    func choose(_ language: AppLanguage) {
        guard language != self.language else { return }
        UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
        Self.current = language
        self.language = language
    }
}

extension String {
    /// `key` in the app's chosen language, not the one iOS launched it in.
    /// Shadows Foundation's own for every call that names no bundle.
    init(localized key: String.LocalizationValue, comment: StaticString? = nil) {
        let language = AppLanguage.current
        self.init(localized: key, table: nil, bundle: language.bundle ?? .main, locale: language.locale,
                  comment: comment)
    }
}

extension View {
    /// The app in its chosen language: SwiftUI's locale set to it, and every
    /// screen drawn afresh when it changes.
    func appLanguage(_ language: AppLanguage) -> some View {
        environment(\.locale, language.locale)
            .id(language)
    }
}
