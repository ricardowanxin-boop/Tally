import Foundation

enum L10n {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, bundle: .main, comment: "")
    }

    static func string(_ key: String, fallback: String) -> String {
        let localizedValue = NSLocalizedString(key, bundle: .main, value: fallback, comment: "")

        if shouldPreferChineseFallback(localizedValue: localizedValue) {
            return fallback
        }

        return localizedValue
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: .autoupdatingCurrent, arguments: arguments)
    }

    static func format(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        String(format: string(key, fallback: fallback), locale: .autoupdatingCurrent, arguments: arguments)
    }

    static func percentage(
        _ value: Double,
        maximumFractionDigits: Int = 0,
        minimumFractionDigits: Int = 0,
        alwaysShowSign: Bool = false
    ) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = maximumFractionDigits
        formatter.minimumFractionDigits = minimumFractionDigits

        if alwaysShowSign {
            formatter.positivePrefix = formatter.plusSign + formatter.positivePrefix
        }

        if let formatted = formatter.string(from: NSNumber(value: value)) {
            return formatted
        }

        let percentageValue = Int((value * 100).rounded())
        let sign = alwaysShowSign && value >= 0 ? "+" : ""
        return "\(sign)\(percentageValue)%"
    }

    private static func shouldPreferChineseFallback(localizedValue: String) -> Bool {
        let preferredLanguage = preferredLanguageIdentifier
        guard preferredLanguage.hasPrefix("zh") else { return false }

        let resolvedLocalization = Bundle.main.preferredLocalizations.first?.lowercased() ?? ""
        return !resolvedLocalization.hasPrefix("zh")
    }

    private static var preferredLanguageIdentifier: String {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-AppleLanguages"), arguments.indices.contains(index + 1) {
            let rawValue = arguments[index + 1]
                .trimmingCharacters(in: CharacterSet(charactersIn: "()"))
                .split(separator: ",")
                .first?
                .trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
                .lowercased()

            if let rawValue, !rawValue.isEmpty {
                return rawValue
            }
        }

        if let languages = UserDefaults.standard.array(forKey: "AppleLanguages") as? [String],
           let firstLanguage = languages.first?.lowercased(),
           !firstLanguage.isEmpty {
            return firstLanguage
        }

        return Locale.preferredLanguages.first?.lowercased() ?? ""
    }
}

extension String {
    var localized: String {
        L10n.string(self)
    }
}
