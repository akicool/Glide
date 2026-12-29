import Foundation

/// Interface language. The English text doubles as the key; translations are in Resources/*.lproj.
enum Language: String, CaseIterable {
    case system = "", english = "en", russian = "ru"

    /// Set from Settings, so that the interface can switch without a restart.
    static var current = Language.system { didSet { bundle = current.makeBundle() } }
    private static var bundle = current.makeBundle()

    static func translate(_ key: String) -> String { bundle?.localizedString(forKey: key, value: key, table: nil) ?? key }

    /// For numbers, which should match the text around them.
    static var locale: Locale { Locale(identifier: current.code) }

    private var code: String { self == .system ? Bundle.main.preferredLocalizations.first ?? "en" : rawValue }

    /// nil for English, which needs no translation.
    private func makeBundle() -> Bundle? {
        Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
    }
}

/// Translates interface text. Pass values separately: `tr("Quit %@", name)`.
func tr(_ key: String, _ values: CVarArg...) -> String {
    let text = Language.translate(key)
    return values.isEmpty ? text : String(format: text, arguments: values)
}
