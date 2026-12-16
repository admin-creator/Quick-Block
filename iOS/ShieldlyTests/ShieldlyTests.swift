import XCTest
@testable import Shieldly

final class ConsentTests: XCTestCase {
    func testAuthorizationWorksOnceOnly() throws {
        let request = ConsentRequest.deviceStatus()
        let authorization = try XCTUnwrap(request.allow())
        XCTAssertNil(request.allow(), "one question, one approval")
        try authorization.consume(kind: .deviceStatus, subject: "device")
        XCTAssertThrowsError(try authorization.consume(kind: .deviceStatus, subject: "device"))
    }

    func testCancelledRequestCannotBeAllowed() {
        let request = ConsentRequest.deviceStatus()
        request.cancel()
        XCTAssertNil(request.allow())
    }

    func testApprovalForOneFileCannotReadAnother() async throws {
        let approved = try temporaryFile("a.txt", "hello")
        let other = try temporaryFile("b.txt", "secret")
        let authorization = try XCTUnwrap(ConsentRequest.file(approved).allow())
        do {
            _ = try await FileInspector.inspect(url: other, authorization: authorization)
            XCTFail("must not read a file the user did not approve")
        } catch ConsentError.doesNotMatch {}
    }
}

final class FileInspectorTests: XCTestCase {
    private func codes(_ name: String, _ content: String) async throws -> [FindingCode] {
        let url = try temporaryFile(name, content)
        let authorization = try XCTUnwrap(ConsentRequest.file(url).allow())
        return try await FileInspector.inspect(url: url, authorization: authorization).findings.map(\.code)
    }

    func testHashAndNoEngine() async throws {
        let url = try temporaryFile("note.txt", "abc")
        let authorization = try XCTUnwrap(ConsentRequest.file(url).allow())
        let result = try await FileInspector.inspect(url: url, authorization: authorization)
        XCTAssertEqual(result.sha256, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertFalse(result.engineAvailable)
        XCTAssertTrue(result.findings.isEmpty)
    }

    func testStructuralWarnings() async throws {
        let mismatch = try await codes("photo.pdf", "<html></html>")
        XCTAssertEqual(mismatch, [.typeMismatch])
        let disguised = try await codes("invoice.pdf.exe", "MZ....")
        XCTAssertEqual(disguised, [.doubleExtension, .executable])
        let pdf = try await codes("a.pdf", "%PDF-1.7 /JavaScript")
        XCTAssertEqual(pdf, [.pdfActiveContent])
        let empty = try await codes("a.txt", "")
        XCTAssertEqual(empty, [.emptyFile])
    }

    func testMarkerSplitAcrossChunks() async throws {
        let padding = String(repeating: "a", count: 256 * 1024 - 9 - 5)
        let result = try await codes("big.pdf", "%PDF-1.7 " + padding + "/JavaScript")
        XCTAssertEqual(result, [.pdfActiveContent])
    }

    func testWarningsNeverClaimConfirmedThreat() {
        let findings = FileInspector.analyze(name: "x.exe", size: 10, head: Data("MZ".utf8), markers: [])
        XCTAssertEqual(ScanOutcome.from(findings), .warnings)
    }
}

@MainActor
final class HistoryStoreTests: XCTestCase {
    func testPersistsAndClears() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let store = HistoryStore(fileURL: url)
        let record = ScanRecord(kind: .selectedFile, itemName: "a.txt", approvedAt: Date())
        store.add(record)

        let reloaded = HistoryStore(fileURL: url)
        XCTAssertEqual(reloaded.records.first?.status, .cancelled, "interrupted scans are not shown as running")

        reloaded.clear()
        reloaded.update(record.id) { $0.status = .completed }
        XCTAssertTrue(HistoryStore(fileURL: url).records.isEmpty, "a late result must not restore cleared history")
    }
}

final class LocalizationTests: XCTestCase {
    func testEveryFindingHasText() {
        for code in FindingCode.allCases {
            XCTAssertNotEqual(L("finding.\(code.rawValue)"), "finding.\(code.rawValue)")
        }
    }
}

private func temporaryFile(_ name: String, _ content: String) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(name)
    try Data(content.utf8).write(to: url)
    return url
}
