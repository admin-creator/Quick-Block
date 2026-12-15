import Foundation

enum ScanKind: String, Codable {
    case deviceStatus
    case selectedFile
}

enum ConsentError: Error {
    case alreadyUsed
    case doesNotMatch
}

/// Proof that the user tapped "Allow scan" for ONE specific scan.
/// Only `ConsentRequest.allow()` can create it, and it works exactly once.
/// It is never persisted, so an earlier approval cannot be replayed.
final class ScanAuthorization {
    let kind: ScanKind
    let subject: String
    let approvedAt: Date
    private let lock = NSLock()
    private var used = false

    fileprivate init(kind: ScanKind, subject: String) {
        self.kind = kind
        self.subject = subject
        self.approvedAt = Date()
    }

    func consume(kind: ScanKind, subject: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !used else { throw ConsentError.alreadyUsed }
        guard self.kind == kind, self.subject == subject else { throw ConsentError.doesNotMatch }
        used = true
    }
}

/// One pending question to the user. A new one is created for every scan.
final class ConsentRequest: Identifiable {
    let id = UUID()
    let kind: ScanKind
    /// Identifies what is being approved: a file URL string, or "device".
    let subject: String
    let displayName: String?
    private var decided = false

    init(kind: ScanKind, subject: String, displayName: String? = nil) {
        self.kind = kind
        self.subject = subject
        self.displayName = displayName
    }

    static func deviceStatus() -> ConsentRequest {
        ConsentRequest(kind: .deviceStatus, subject: "device")
    }

    static func file(_ url: URL) -> ConsentRequest {
        ConsentRequest(kind: .selectedFile, subject: url.absoluteString, displayName: url.lastPathComponent)
    }

    /// Returns nil if the request was already allowed or cancelled.
    func allow() -> ScanAuthorization? {
        guard !decided else { return nil }
        decided = true
        return ScanAuthorization(kind: kind, subject: subject)
    }

    func cancel() {
        decided = true
    }
}
