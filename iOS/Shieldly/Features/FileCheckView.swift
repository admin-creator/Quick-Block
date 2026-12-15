import SwiftUI

@MainActor
final class FileCheckModel: ObservableObject {
    @Published var showPicker = false
    @Published var consent: ConsentRequest?
    @Published private(set) var selected: URL?
    @Published private(set) var progress: Double?
    @Published private(set) var recordID: UUID?
    @Published var confirmDelete = false
    @Published private(set) var message: String?

    private var pending: URL?
    private var task: Task<Void, Never>?

    func picked(_ url: URL?) {
        showPicker = false
        guard let url else { return }
        pending = url
    }

    /// Called after the picker has fully closed, so the consent sheet can be presented.
    func pickerClosed() {
        guard let url = pending else { return }
        pending = nil
        selected = url
        recordID = nil
        message = nil
        consent = .file(url)
    }

    func askAgain() {
        guard progress == nil, let url = selected else { return }
        message = nil
        consent = .file(url)
    }

    func decide(_ authorization: ScanAuthorization?, history: HistoryStore) {
        consent = nil
        guard let authorization else {
            message = L("file.notScanned")
            return
        }
        guard progress == nil, let url = selected else { return }
        progress = 0
        let record = ScanRecord(kind: .selectedFile, itemName: url.lastPathComponent, approvedAt: authorization.approvedAt)
        history.add(record)
        recordID = record.id

        task = Task {
            do {
                let result = try await FileInspector.inspect(url: url, authorization: authorization) { value in
                    Task { @MainActor [weak self] in
                        if self?.progress != nil { self?.progress = value }
                    }
                }
                let isEmpty = result.findings.contains { $0.code == .emptyFile }
                history.update(record.id) {
                    $0.sha256 = result.sha256
                    $0.findings = result.findings
                    $0.engineAvailable = result.engineAvailable
                    $0.outcome = isEmpty ? .incomplete : ScanOutcome.from(result.findings)
                    $0.status = .completed
                    $0.finishedAt = Date()
                }
            } catch {
                history.update(record.id) {
                    $0.status = Task.isCancelled ? .cancelled : .failed
                    $0.outcome = .incomplete
                    $0.finishedAt = Date()
                }
                message = L(Task.isCancelled ? "file.stopped" : "file.readFailed")
            }
            progress = nil
        }
    }

    func stop() {
        task?.cancel()
    }

    /// Runs only from the separate delete confirmation.
    func deleteSelected(history: HistoryStore) {
        guard progress == nil, let url = selected else { return }
        let approvedAt = Date()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var removed = false
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &coordinationError) { target in
            removed = (try? FileManager.default.removeItem(at: target)) != nil
        }
        if let recordID {
            history.update(recordID) {
                $0.actions.append(UserAction(kind: .deleteFile, approvedAt: approvedAt, succeeded: removed))
            }
        }
        message = L(removed ? "file.deleted" : "file.deleteFailed")
        if removed { selected = nil }
    }
}

struct FileCheckView: View {
    @EnvironmentObject private var history: HistoryStore
    @StateObject private var model = FileCheckModel()

    private var record: ScanRecord? { history.records.first { $0.id == model.recordID } }

    var body: some View {
        List {
            Section {
                Text(L("file.intro"))
                Button {
                    model.showPicker = true
                } label: {
                    Label(L("file.choose"), systemImage: "folder")
                }
                .disabled(model.progress != nil)
                if let url = model.selected {
                    LabeledContent(L("consent.selected"), value: url.lastPathComponent)
                    Button(L(record == nil ? "file.check" : "file.checkAgain")) { model.askAgain() }
                        .disabled(model.progress != nil)
                }
                if let message = model.message { Text(message).accessibilityAddTraits(.updatesFrequently) }
            }

            if let progress = model.progress {
                Section {
                    ProgressView(value: progress) { Text(L("file.checking")) }
                    Button(L("file.stop"), role: .cancel) { model.stop() }
                }
            } else if let record {
                ResultSections(record: record)
                if model.selected != nil {
                    Section {
                        Button(L("file.delete"), role: .destructive) { model.confirmDelete = true }
                    }
                }
            }
        }
        .navigationTitle(L("file.title"))
        .sheet(isPresented: $model.showPicker, onDismiss: { model.pickerClosed() }) {
            DocumentPicker(onPick: { model.picked($0) }).ignoresSafeArea()
        }
        .sheet(item: $model.consent) { request in
            ConsentSheet(request: request) { model.decide($0, history: history) }
        }
        .confirmationDialog(L("file.deleteTitle"), isPresented: $model.confirmDelete, titleVisibility: .visible) {
            Button(L("file.deleteConfirm"), role: .destructive) { model.deleteSelected(history: history) }
            Button(L("common.cancel"), role: .cancel) {}
        } message: {
            Text(L("file.deleteMessage", model.selected?.lastPathComponent ?? ""))
        }
    }
}
