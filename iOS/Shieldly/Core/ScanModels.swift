import Foundation

enum FindingSeverity: String, Codable {
    case info
    /// Something worth caution. NOT proof of malware.
    case warning
    /// Only a real, connected threat engine may produce this.
    case confirmedThreat
}

enum FindingCode: String, Codable, CaseIterable {
    case eicarTestFile, executable, script, configurationProfile, officeMacros
    case pdfActiveContent, typeMismatch, doubleExtension, hiddenNameCharacters
    case androidPackage, emptyFile, engineThreat
    case noPasscode, screenCaptured
}

struct Finding: Codable, Equatable, Identifiable {
    var id: String { code.rawValue + (detail ?? "") }
    let code: FindingCode
    let severity: FindingSeverity
    var detail: String? = nil
}

enum ScanStatus: String, Codable {
    case inProgress, completed, failed, cancelled
}

enum ScanOutcome: String, Codable {
    case noWarnings, warnings, threatConfirmed, incomplete

    static func from(_ findings: [Finding]) -> ScanOutcome {
        if findings.contains(where: { $0.severity == .confirmedThreat }) { return .threatConfirmed }
        if findings.contains(where: { $0.severity == .warning }) { return .warnings }
        return .noWarnings
    }
}

/// A fact reported by an iOS status check. `valueKey` is a localization key; `value` is literal text.
struct StatusFact: Codable, Equatable, Identifiable {
    var id: String { nameKey }
    let nameKey: String
    var valueKey: String? = nil
    var value: String? = nil
}

struct UserAction: Codable, Equatable, Identifiable {
    enum Kind: String, Codable { case deleteFile }
    var id = UUID()
    let kind: Kind
    let approvedAt: Date
    let succeeded: Bool
}

struct ScanRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    let kind: ScanKind
    /// File name for file checks. Never the file's contents.
    let itemName: String?
    let approvedAt: Date
    var finishedAt: Date? = nil
    var status: ScanStatus = .inProgress
    var outcome: ScanOutcome? = nil
    var findings: [Finding] = []
    var facts: [StatusFact] = []
    var sha256: String? = nil
    var engineAvailable = false
    var actions: [UserAction] = []

    var isAlert: Bool { findings.contains { $0.severity != .info } }
}
