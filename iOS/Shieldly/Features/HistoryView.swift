import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var history: HistoryStore
    @State private var alertsOnly = false
    @State private var confirmClear = false

    private var shown: [ScanRecord] { alertsOnly ? history.alerts : history.records }

    var body: some View {
        List {
            Picker(L("history.filter"), selection: $alertsOnly) {
                Text(L("history.all")).tag(false)
                Text(L("history.alerts")).tag(true)
            }
            .pickerStyle(.segmented)

            if history.saveFailed { Text(L("history.saveFailed")).foregroundStyle(.red) }
            if shown.isEmpty {
                Text(L("history.empty")).foregroundStyle(.secondary)
            } else {
                ForEach(shown) { record in
                    NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) }
                }
            }
            Section { Text(L("history.note")).font(.footnote).foregroundStyle(.secondary) }
        }
        .navigationTitle(L("history.title"))
        .toolbar {
            Button(L("history.clear"), role: .destructive) { confirmClear = true }
                .disabled(history.records.isEmpty)
        }
        .confirmationDialog(L("history.clearTitle"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(L("history.clear"), role: .destructive) { history.clear() }
            Button(L("common.cancel"), role: .cancel) {}
        } message: {
            Text(L("history.clearMessage"))
        }
    }
}

struct RecordDetailView: View {
    @EnvironmentObject private var history: HistoryStore
    let recordID: UUID

    // Explicit so other files can create this view despite the private property above.
    init(recordID: UUID) {
        self.recordID = recordID
    }

    var body: some View {
        List {
            if let record = history.records.first(where: { $0.id == recordID }) {
                Section(L("record.approval")) {
                    LabeledContent(L("record.item"), value: record.title)
                    LabeledContent(L("record.approvedWhat"),
                                   value: L(record.kind == .selectedFile ? "consent.file.what" : "consent.device.what"))
                    LabeledContent(L("record.approvedAt"), value: record.approvedAt.shortText)
                    if let finished = record.finishedAt {
                        LabeledContent(L("record.finishedAt"), value: finished.shortText)
                    }
                }
                ResultSections(record: record)
                if !record.actions.isEmpty {
                    Section(L("record.actions")) {
                        ForEach(record.actions) { action in
                            LabeledContent(L(action.succeeded ? "record.deleteOK" : "record.deleteFailed"),
                                           value: action.approvedAt.shortText)
                        }
                    }
                }
            } else {
                Text(L("history.empty"))
            }
        }
        .navigationTitle(L("record.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
