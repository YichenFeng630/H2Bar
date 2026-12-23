import Foundation

/// Keys are the English text; translations live in Resources/<language>.lproj.
func localized(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}
