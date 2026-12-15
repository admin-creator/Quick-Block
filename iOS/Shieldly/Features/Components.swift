import SwiftUI

extension ScanOutcome {
    var key: String { "outcome.\(rawValue)" }

    var icon: String {
        switch self {
        case .noWarnings: return "checkmark.circle"
        case .warnings: return "exclamationmark.triangle.fill"
        case .threatConfirmed: return "xmark.octagon.fill"
        case .incomplete: return "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .noWarnings: return .accentColor
        case .warnings: return .orange
        case .threatConfirmed: return .red
        case .incomplete: return .secondary
        }
    }
}

extension ScanRecord {
    var title: String { itemName ?? L("scan.deviceTitle") }
    var statusText: String {
        if status == .completed, let outcome { return L(outcome.key) }
        return L("status.\(status.rawValue)")
    }
    var icon: String { status == .completed ? (outcome ?? .incomplete).icon : "questionmark.circle" }
    var color: Color { status == .completed ? (outcome ?? .incomplete).color : .secondary }
}

struct RecordRow: View {
    let record: ScanRecord

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: record.icon)
                .foregroundStyle(record.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(record.title).font(.headline)
                Text(record.statusText).font(.subheadline)
                Text(record.approvedAt.shortText).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FindingRow: View {
    let finding: Finding

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(L("severity.\(finding.severity.rawValue)"),
                  systemImage: finding.severity == .info ? "info.circle" : "exclamationmark.triangle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(finding.severity == .confirmedThreat ? Color.red : finding.severity == .warning ? Color.orange : Color.secondary)
            Text(L("finding.\(finding.code.rawValue)"))
            if let detail = finding.detail { Text(detail).font(.footnote) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Results of one scan, used right after a scan and from history.
struct ResultSections: View {
    let record: ScanRecord

    var body: some View {
        Section(L("result.title")) {
            Label(record.statusText, systemImage: record.icon)
                .font(.headline)
                .foregroundStyle(record.color)
            if record.kind == .selectedFile {
                Text(L(record.engineAvailable ? "result.engineUsed" : "result.noEngine"))
            }
            Text(L(record.kind == .selectedFile ? "result.limitsFile" : "result.limitsDevice"))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if !record.findings.isEmpty {
            Section(L("result.findings")) {
                ForEach(record.findings) { FindingRow(finding: $0) }
            }
        }
        if !record.facts.isEmpty {
            Section(L("result.facts")) {
                ForEach(record.facts) { fact in
                    LabeledContent(L(fact.nameKey), value: fact.valueKey.map { L($0) } ?? fact.value ?? "")
                }
            }
        }
        if record.status == .completed {
            Section(L("result.nextSteps")) {
                if record.kind == .deviceStatus {
                    Text(L("next.update"))
                    if record.findings.contains(where: { $0.code == .noPasscode }) { Text(L("next.passcode")) }
                } else if record.isAlert {
                    Text(L("next.dontOpen"))
                    Text(L("next.verifySender"))
                    Text(L("next.deleteIfUnsure"))
                } else {
                    Text(L("next.stillCareful"))
                }
            }
        }
        if let hash = record.sha256 {
            Section(L("result.fingerprint")) {
                Text(hash).font(.footnote.monospaced()).textSelection(.enabled)
            }
        }
    }
}
