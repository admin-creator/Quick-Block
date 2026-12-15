import SwiftUI

@MainActor
final class DeviceCheckModel: ObservableObject {
    @Published var consent: ConsentRequest?
    @Published private(set) var running = false
    @Published private(set) var lastResultID: UUID?

    func askConsent() {
        guard !running else { return }
        consent = .deviceStatus()
    }

    func decide(_ authorization: ScanAuthorization?, history: HistoryStore) {
        consent = nil
        guard let authorization, !running else { return }
        running = true
        let record = ScanRecord(kind: .deviceStatus, itemName: nil, approvedAt: authorization.approvedAt)
        history.add(record)
        Task {
            do {
                let report = try await DeviceStatusChecker.run(authorization: authorization)
                history.update(record.id) {
                    $0.facts = report.facts
                    $0.findings = report.findings
                    $0.outcome = .from(report.findings)
                    $0.status = .completed
                    $0.finishedAt = Date()
                }
            } catch {
                history.update(record.id) {
                    $0.status = .failed
                    $0.outcome = .incomplete
                    $0.finishedAt = Date()
                }
            }
            lastResultID = record.id
            running = false
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var history: HistoryStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = DeviceCheckModel()
    @State private var safari: SafariExtensionStatus?

    var body: some View {
        List {
            Section(L("home.status")) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(statusTitle, systemImage: history.lastCompleted?.icon ?? "shield")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(history.lastCompleted?.color ?? .secondary)
                    Text(L("home.statusNote")).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                Button {
                    model.askConsent()
                } label: {
                    Label(L("home.check"), systemImage: "checklist")
                }
                .disabled(model.running)
                if model.running { ProgressView(L("home.checking")) }
                if let id = model.lastResultID, history.records.contains(where: { $0.id == id }) {
                    NavigationLink(L("home.viewResult")) { RecordDetailView(recordID: id) }
                }
            }

            Section(L("home.lastCheck")) {
                if let last = history.lastCompleted {
                    NavigationLink { RecordDetailView(recordID: last.id) } label: { RecordRow(record: last) }
                } else {
                    Text(L("home.noCheck")).foregroundStyle(.secondary)
                }
            }

            Section(L("home.safari")) {
                LabeledContent(L("fact.safariExtension"), value: L(safari?.key ?? "common.loading"))
                Text(L("safari.onlySafari")).font(.footnote).foregroundStyle(.secondary)
            }

            Section(L("home.alerts")) {
                if history.alerts.isEmpty {
                    Text(L("home.noAlerts")).foregroundStyle(.secondary)
                } else {
                    ForEach(history.alerts.prefix(3)) { record in
                        NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) }
                    }
                }
            }
        }
        .navigationTitle("Shieldly")
        .task { safari = await SafariExtension.status() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { safari = await SafariExtension.status() } }
        }
        .sheet(item: $model.consent) { request in
            ConsentSheet(request: request) { model.decide($0, history: history) }
        }
    }

    private var statusTitle: String {
        guard let last = history.lastCompleted, let outcome = last.outcome else { return L("home.notChecked") }
        let scope = L(last.kind == .deviceStatus ? "home.scope.device" : "home.scope.file")
        return "\(scope): \(L(outcome.key))"
    }
}
