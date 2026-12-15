import CryptoKit
import Foundation

struct FileInspection: Equatable {
    let sha256: String
    let findings: [Finding]
    let engineAvailable: Bool
}

enum DetectedType: String {
    case pdf, png, jpeg, gif, zip, windowsExecutable, elf, machO, androidDex, script
}

/// Limited, on-device structural checks. This is NOT a malware scanner.
enum FileInspector {
    private static let chunkSize = 256 * 1024

    /// Reads the file only after consuming a matching, unused authorization.
    static func inspect(
        url: URL,
        authorization: ScanAuthorization,
        engine: ThreatScanningEngine = UnavailableThreatEngine(),
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> FileInspection {
        try authorization.consume(kind: .selectedFile, subject: url.absoluteString)

        let work = Task.detached(priority: .userInitiated) { () throws -> FileInspection in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            var coordinationError: NSError?
            var result: Result<FileInspection, Error> = .failure(CocoaError(.fileReadUnknown))
            NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &coordinationError) { readURL in
                result = Result { try Self.read(readURL, name: url.lastPathComponent, engine: engine, progress: progress) }
            }
            if let coordinationError { throw coordinationError }
            return try result.get()
        }
        return try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
    }

    private static func read(
        _ url: URL,
        name: String,
        engine: ThreatScanningEngine,
        progress: @Sendable (Double) -> Void
    ) throws -> FileInspection {
        let total = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        var head = Data()
        var tail = Data()
        var markers = Set<String>()
        var done = 0
        let wanted = ["/JavaScript", "/Launch", "vbaProject.bin", "<key>PayloadType</key>", "<string>Configuration</string>"]

        while true {
            try Task.checkCancellation()
            guard let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty else { break }
            hasher.update(data: chunk)
            if head.count < 512 { head.append(chunk.prefix(512 - head.count)) }

            // Keep a short overlap so a marker split across two chunks is still found.
            var window = tail
            window.append(chunk)
            for marker in wanted where !markers.contains(marker) {
                if window.range(of: Data(marker.utf8)) != nil { markers.insert(marker) }
            }
            tail = Data(window.suffix(64))

            done += chunk.count
            if total > 0 { progress(min(1, Double(done) / Double(total))) }
        }

        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        var findings = analyze(name: name, size: done, head: head, markers: markers)
        if engine.isAvailable {
            findings += try engine.threats(in: url, sha256: digest)
                .map { Finding(code: .engineThreat, severity: .confirmedThreat, detail: $0) }
        }
        progress(1)
        return FileInspection(sha256: digest, findings: findings, engineAvailable: engine.isAvailable)
    }

    static func detectType(_ head: Data) -> DetectedType? {
        let bytes = [UInt8](head.prefix(8))
        func starts(_ signature: [UInt8]) -> Bool { bytes.starts(with: signature) }
        if starts(Array("%PDF".utf8)) { return .pdf }
        if starts([0x89, 0x50, 0x4E, 0x47]) { return .png }
        if starts([0xFF, 0xD8, 0xFF]) { return .jpeg }
        if starts(Array("GIF8".utf8)) { return .gif }
        if starts([0x50, 0x4B, 0x03, 0x04]) { return .zip }
        if starts(Array("MZ".utf8)) { return .windowsExecutable }
        if starts([0x7F, 0x45, 0x4C, 0x46]) { return .elf }
        if starts([0xFE, 0xED, 0xFA, 0xCE]) || starts([0xFE, 0xED, 0xFA, 0xCF]) || starts([0xCE, 0xFA, 0xED, 0xFE])
            || starts([0xCF, 0xFA, 0xED, 0xFE]) || starts([0xCA, 0xFE, 0xBA, 0xBE]) { return .machO }
        if starts(Array("dex\n".utf8)) { return .androidDex }
        if starts(Array("#!".utf8)) { return .script }
        return nil
    }

    /// The industry-standard harmless antivirus test string, split so this source file is not flagged.
    private static let eicar = #"X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-"# + #"ANTIVIRUS-TEST-FILE!$H+H*"#

    static func analyze(name: String, size: Int, head: Data, markers: Set<String>) -> [Finding] {
        var findings: [Finding] = []
        func warn(_ code: FindingCode) {
            if !findings.contains(where: { $0.code == code }) {
                findings.append(Finding(code: code, severity: .warning))
            }
        }

        let hidden: Set<UInt32> = [0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069]
        if name.unicodeScalars.contains(where: { hidden.contains($0.value) }) { warn(.hiddenNameCharacters) }

        let parts = name.lowercased().split(separator: ".").map(String.init)
        let ext = parts.count > 1 ? parts[parts.count - 1] : ""
        let harmlessLooking: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "jpg", "jpeg", "png", "txt", "mp4"]
        let risky: Set<String> = ["exe", "scr", "bat", "cmd", "com", "js", "vbs", "jar", "apk", "sh", "ps1", "msi", "mobileconfig", "html", "htm", "lnk"]
        if parts.count > 2, harmlessLooking.contains(parts[parts.count - 2]), risky.contains(ext) { warn(.doubleExtension) }

        if size == 0 {
            findings.append(Finding(code: .emptyFile, severity: .info))
            return findings
        }

        if size <= 128, head.starts(with: Data(eicar.utf8)) { warn(.eicarTestFile) }

        let type = detectType(head)
        if type == .windowsExecutable || type == .elf || type == .machO || type == .androidDex
            || ["exe", "scr", "msi", "com", "jar"].contains(ext) { warn(.executable) }
        if type == .script || ["sh", "bat", "cmd", "ps1", "vbs", "js"].contains(ext) { warn(.script) }
        if ext == "apk" { warn(.androidPackage) }
        if ext == "mobileconfig"
            || (markers.contains("<key>PayloadType</key>") && markers.contains("<string>Configuration</string>")) {
            warn(.configurationProfile)
        }
        if ["docm", "xlsm", "pptm"].contains(ext) || (type == .zip && markers.contains("vbaProject.bin")) { warn(.officeMacros) }
        if type == .pdf && (markers.contains("/JavaScript") || markers.contains("/Launch")) { warn(.pdfActiveContent) }

        let expected: [String: DetectedType] = [
            "pdf": .pdf, "png": .png, "jpg": .jpeg, "jpeg": .jpeg, "gif": .gif,
            "zip": .zip, "docx": .zip, "xlsx": .zip, "pptx": .zip,
        ]
        if let wanted = expected[ext], wanted != type {
            let images: Set<DetectedType> = [.png, .jpeg, .gif]
            // A picture saved with another picture's extension is common and harmless.
            let isImage = type.map { images.contains($0) } ?? false
            let benign = images.contains(wanted) && isImage
            findings.append(Finding(code: .typeMismatch, severity: benign ? .info : .warning))
        }
        return findings
    }
}
