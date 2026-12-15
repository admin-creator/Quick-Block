import Foundation

/// Looks up a key in Localizable.strings (English and Hindi).
func L(_ key: String, _ arguments: CVarArg...) -> String {
    let format = NSLocalizedString(key, comment: "")
    return arguments.isEmpty ? format : String(format: format, locale: Locale.current, arguments: arguments)
}

extension Date {
    var shortText: String { formatted(date: .abbreviated, time: .shortened) }
}
