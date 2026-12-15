import Foundation

/// Non-secret build settings from Config/Shieldly.xcconfig via Info.plist. No secrets belong here.
enum AppConfig {
    private static func value(_ key: String) -> String? {
        let raw = (Bundle.main.object(forInfoDictionaryKey: key) as? String)?.trimmingCharacters(in: .whitespaces)
        return raw?.isEmpty == false ? raw : nil
    }

    /// HTTPS only. Debug builds may also use http://localhost for the local backend.
    static var apiBaseURL: URL? {
        guard let text = value("ShieldlyAPIBaseURL"), let url = URL(string: text), let host = url.host else { return nil }
        if url.scheme == "https" { return url }
        #if DEBUG
        if url.scheme == "http", host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local") { return url }
        #endif
        return nil
    }

    static var supportEmail: String? { value("ShieldlySupportEmail") }
    static var privacyPolicyURL: URL? { value("ShieldlyPrivacyURL").flatMap(URL.init(string:)) }
    static var termsURL: URL? { value("ShieldlyTermsURL").flatMap(URL.init(string:)) }
}
