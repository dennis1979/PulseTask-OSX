import AppleSiliconTelemetry
import Foundation
import SwiftUI

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case traditionalChinese = "zh-Hant"
    case simplifiedChinese = "zh-Hans"
    case japanese = "ja"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system:
            return L10n.string("System Default")
        case .english:
            return "English"
        case .traditionalChinese:
            return "繁體中文"
        case .simplifiedChinese:
            return "简体中文"
        case .japanese:
            return "日本語"
        }
    }

    public var languageCode: String {
        switch self {
        case .system:
            return Self.resolvedSystemLanguageCode()
        case .english:
            return "en"
        case .traditionalChinese:
            return "zh-Hant"
        case .simplifiedChinese:
            return "zh-Hans"
        case .japanese:
            return "ja"
        }
    }

    public var locale: Locale {
        Locale(identifier: languageCode)
    }

    /// Resolves macOS preferred languages against supported locales, defaulting to English (`en`).
    public static func resolvedSystemLanguageCode() -> String {
        for preferred in Locale.preferredLanguages {
            let normalized = preferred.lowercased()
            if normalized.hasPrefix("zh-hant") || normalized.hasPrefix("zh-tw") || normalized.hasPrefix("zh-hk") || normalized.hasPrefix("zh-mo") {
                return "zh-Hant"
            }
            if normalized.hasPrefix("zh-hans") || normalized.hasPrefix("zh-cn") || normalized.hasPrefix("zh-sg") || normalized == "zh" {
                return "zh-Hans"
            }
            if normalized.hasPrefix("ja") {
                return "ja"
            }
            if normalized.hasPrefix("en") {
                return "en"
            }
        }
        return "en"
    }

    public static func resolvedSystemLocale() -> Locale {
        Locale(identifier: resolvedSystemLanguageCode())
    }
}

/// Centralized runtime localization lookup supporting both compiled `.lproj` bundles and `.loctable` catalogs.
public enum L10n {
    private static let cacheLock = NSLock()
    /// Guarded by `cacheLock`.
    nonisolated(unsafe) private static var bundleCache: [String: Bundle] = [:]

    public static func string(_ key: String, locale: Locale = AppLanguage.resolvedSystemLocale(), bundle: Bundle = .main) -> String {
        let code = canonicalCode(for: locale)
        if let lprojBundle = localizedBundle(for: code, in: bundle) {
            let value = lprojBundle.localizedString(forKey: key, value: nil, table: nil)
            if value != key || code == "en" {
                return value
            }
        }
        if let enBundle = localizedBundle(for: "en", in: bundle) {
            return enBundle.localizedString(forKey: key, value: key, table: nil)
        }
        return String(localized: String.LocalizationValue(key), bundle: bundle, locale: locale)
    }

    public static func format(_ key: String, locale: Locale = AppLanguage.resolvedSystemLocale(), bundle: Bundle = .main, _ args: CVarArg...) -> String {
        let template = string(key, locale: locale, bundle: bundle)
        return String(format: template, locale: locale, arguments: args)
    }

    private static func canonicalCode(for locale: Locale) -> String {
        let id = locale.identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if id.hasPrefix("zh-hant") || id.hasPrefix("zh-tw") || id.hasPrefix("zh-hk") || id.hasPrefix("zh-mo") {
            return "zh-Hant"
        }
        if id.hasPrefix("zh-hans") || id.hasPrefix("zh-cn") || id.hasPrefix("zh-sg") || id == "zh" {
            return "zh-Hans"
        }
        if id.hasPrefix("ja") {
            return "ja"
        }
        return "en"
    }

    private static func localizedBundle(for code: String, in bundle: Bundle) -> Bundle? {
        // Looked up for every visible label on every refresh, so avoid hitting the file system each time.
        let cacheKey = "\(bundle.bundlePath)|\(code)"
        return cacheLock.withLock {
            if let cached = bundleCache[cacheKey] { return cached }
            guard let path = bundle.path(forResource: code, ofType: "lproj"),
                  let localized = Bundle(path: path) else {
                return nil
            }
            bundleCache[cacheKey] = localized
            return localized
        }
    }
}
