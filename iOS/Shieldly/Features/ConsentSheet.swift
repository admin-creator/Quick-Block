import SwiftUI

/// Shown before EVERY scan. Closing it by any route other than "Allow scan" means no.
struct ConsentSheet: View {
    let request: ConsentRequest
    let onDecision: (ScanAuthorization?) -> Void

    private var prefix: String { request.kind == .selectedFile ? "consent.file" : "consent.device" }

    var body: some View {
        NavigationStack {
            List {
                if let name = request.displayName {
                    Section(L("consent.selected")) { Text(name) }
                }
                Section(L("consent.what")) { Text(L("\(prefix).what")) }
                Section(L("consent.why")) { Text(L("\(prefix).why")) }
                Section(L("consent.where")) { Text(L("\(prefix).where")) }
                Section(L("consent.server")) { Text(L("consent.server.none")) }
            }
            .navigationTitle(L("consent.title"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        onDecision(request.allow())
                    } label: {
                        Text(L("consent.allow")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("consent.allow")

                    Button(role: .cancel) {
                        request.cancel()
                        onDecision(nil)
                    } label: {
                        Text(L("common.cancel")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("consent.cancel")
                }
                .controlSize(.large)
                .padding()
                .background(.bar)
            }
        }
        // Swiping the sheet away ends here; this is a no-op after Allow.
        .onDisappear { request.cancel() }
    }
}
