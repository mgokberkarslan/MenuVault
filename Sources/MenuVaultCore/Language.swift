import Foundation

/// The language choice in the settings.
enum AppLanguage: String, CaseIterable {
    case system, turkish = "tr", english = "en", german = "de", french = "fr", spanish = "es"

    /// Languages are listed under their own names so that anyone can find theirs, even from the wrong language.
    var title: String {
        switch self {
        case .system: S.systemLanguage
        case .turkish: "Türkçe"
        case .english: "English"
        case .german: "Deutsch"
        case .french: "Français"
        case .spanish: "Español"
        }
    }

    /// The language to display. English if the system language is not supported.
    func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        let code = preferred.first.flatMap { Locale.Language(identifier: $0).languageCode?.identifier }
        return code.flatMap(AppLanguage.init) ?? .english
    }

    /// Protected by a lock because error messages can also be created on background threads.
    static var current: AppLanguage {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var stored = AppLanguage.system
}

/// The text in the selected language. Every language is required; a missing translation does not compile.
func L(_ turkish: String, _ english: String, _ german: String, _ french: String, _ spanish: String, in language: AppLanguage = .current) -> String {
    switch language.resolved() {
    case .turkish: turkish
    case .german: german
    case .french: french
    case .spanish: spanish
    case .english, .system: english
    }
}
