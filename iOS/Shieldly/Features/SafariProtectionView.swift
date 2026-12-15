import SwiftUI

struct SafariProtectionView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var status: SafariExtensionStatus?
    @State private var showManualHint = false

    var body: some View {
        List {
            Section {
                LabeledContent(L("fact.safariExtension"), value: L(status?.key ?? "common.loading"))
                Button(L("safari.openSettings")) {
                    Task { showManualHint = !(await SafariExtension.openSettings()) }
                }
                if showManualHint { Text(L("safari.manualHint")).font(.footnote) }
                Button(L("safari.refresh")) { Task { status = await SafariExtension.status() } }
            }
            Section(L("safari.setup")) {
                ForEach(1...5, id: \.self) { step in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(step).").monospacedDigit().foregroundStyle(.secondary)
                        Text(L("safari.step\(step)"))
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Section(L("safari.covers")) {
                Text(L("safari.coversText"))
                Text(L("safari.popups"))
            }
            Section(L("safari.notCovers")) {
                Label(L("safari.onlySafari"), systemImage: "exclamationmark.circle")
            }
        }
        .navigationTitle(L("safari.title"))
        .task { status = await SafariExtension.status() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { status = await SafariExtension.status() } }
        }
    }
}
