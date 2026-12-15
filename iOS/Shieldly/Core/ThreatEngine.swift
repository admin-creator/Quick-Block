import Foundation

/// Plug a real, licensed on-device malware engine in here.
/// If an engine would upload anything, the consent screen and privacy text MUST be changed first.
protocol ThreatScanningEngine: Sendable {
    var isAvailable: Bool { get }
    /// Names of threats the engine has positively identified.
    func threats(in url: URL, sha256: String) throws -> [String]
}

/// The shipped default: no malware engine or threat database is connected.
struct UnavailableThreatEngine: ThreatScanningEngine {
    let isAvailable = false
    func threats(in url: URL, sha256: String) throws -> [String] { [] }
}
