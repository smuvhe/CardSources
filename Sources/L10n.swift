import Foundation

/// Tiny two-language helper. The host app's own localizations are reused for
/// the tab title ("lc.tabView.sources"), everything we add is zh-Hans / en.
enum L10n {
    static var isChinese: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") ?? false
    }

    static func t(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }

    /// Case/diacritic-insensitive match used by all search fields.
    func matchesSearch(_ query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
