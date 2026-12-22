import Foundation

/// The one way to read a sentence from the String Catalog (`Resources/Localizable.xcstrings`).
/// How to add copy: see `Resources/README.md`.
enum Copy {
    /// The catalog text for `key`, with `args` filled in (`%@` for text, `%lld` for a number, plural
    /// variations resolved from the number) using the current locale. An unknown or empty key gives a
    /// visible `[key]` or `[empty key]`, never a blank. A text that needs values, asked for with none, also gives `[key]`.
    static func string(_ key: String, _ args: CVarArg...) -> String {
        guard !key.isEmpty else { return "[empty key]" }
        let missing = "[\(key)]"
        let format = Bundle.main.localizedString(forKey: key, value: missing, table: "Localizable")
        if format == missing { return missing }
        if args.isEmpty {
            // A format with a specifier but no values would show "%lld items"; show the key instead.
            let plain = format.replacingOccurrences(of: "%%", with: "")
            return plain.contains("%") ? missing : format.replacingOccurrences(of: "%%", with: "%")
        }
        return String(format: format, locale: .current, arguments: args)
    }
}

extension GuardrailFlag {
    /// The catalog text shown next to an item carrying this flag.
    var text: String {
        switch self {
        case .restrictionConflict: Copy.string("flag.restrictionConflict")
        case .checkUnavailable: Copy.string("flag.checkUnavailable")
        }
    }
}
