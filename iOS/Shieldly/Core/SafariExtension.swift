import Foundation
import SafariServices

enum SafariExtensionStatus: Equatable {
    case enabled, disabled
    /// iOS older than 26.2 has no public API for this.
    case notReportable
    case unavailable

    var key: String {
        switch self {
        case .enabled: return "safari.status.enabled"
        case .disabled: return "safari.status.disabled"
        case .notReportable: return "safari.status.notReportable"
        case .unavailable: return "safari.status.unavailable"
        }
    }
}

enum SafariExtension {
    static var identifier: String { (Bundle.main.bundleIdentifier ?? "") + ".SafariExtension" }

    static func status() async -> SafariExtensionStatus {
        guard #available(iOS 26.2, *) else { return .notReportable }
        do {
            let state = try await SFSafariExtensionManager.stateOfExtension(withIdentifier: identifier)
            return state.isEnabled ? .enabled : .disabled
        } catch {
            return .unavailable
        }
    }

    /// Returns false when iOS cannot open the extension's settings directly; show manual steps instead.
    @MainActor
    static func openSettings() async -> Bool {
        guard #available(iOS 26.2, *) else { return false }
        do {
            try await SFSafariSettings.openExtensionsSettings(forIdentifiers: [identifier])
            return true
        } catch {
            return false
        }
    }
}
