import Combine
import Foundation

/// Local-only scan history. Stored in the app sandbox, encrypted while the device is locked,
/// excluded from backups, and never sent anywhere.
@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [ScanRecord] = []
    @Published private(set) var saveFailed = false

    private let fileURL: URL

    nonisolated static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("scan-history.json")
    }

    init(fileURL: URL = HistoryStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    var alerts: [ScanRecord] { records.filter(\.isAlert) }
    var lastCompleted: ScanRecord? { records.first { $0.status == .completed } }

    func add(_ record: ScanRecord) {
        records.insert(record, at: 0)
        save()
    }

    /// Does nothing if the record was cleared in the meantime.
    func update(_ id: UUID, _ change: (inout ScanRecord) -> Void) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        change(&records[index])
        save()
    }

    func clear() {
        records = []
        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              var stored = try? JSONDecoder().decode([ScanRecord].self, from: data) else { return }
        // A scan still "in progress" at launch was interrupted when the app closed.
        for index in stored.indices where stored[index].status == .inProgress {
            stored[index].status = .cancelled
            stored[index].outcome = .incomplete
        }
        records = stored
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(records).write(to: fileURL, options: [.atomic, .completeFileProtection])
            var url = fileURL
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }
}
