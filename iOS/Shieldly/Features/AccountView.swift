import StoreKit
import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var purchases: PurchaseManager
    @State private var manageSubscriptions = false
    @State private var confirmClear = false
    @State private var sessionMessage: String?

    var body: some View {
        List {
            Section(L("account.subscription")) {
                Text(L(purchases.activeProductIDs.isEmpty ? "account.noSubscription" : "account.activeSubscription"))
                NavigationLink(L("plans.title")) { PlansView() }
                Button(L("account.manage")) { manageSubscriptions = true }
                Button(L("account.restore")) { Task { await purchases.restore() } }
                if purchases.notice == .failed { Text(L("purchase.failed")).font(.footnote) }
            }
            Section(L("account.privacy")) {
                NavigationLink(L("privacy.title")) { PrivacyView() }
                NavigationLink(L("account.history")) { HistoryView() }
                Button(L("history.clear"), role: .destructive) { confirmClear = true }
                    .disabled(history.records.isEmpty)
                Button(L("account.deleteSession"), role: .destructive) { Task { await deleteSession() } }
                if let sessionMessage { Text(sessionMessage).font(.footnote) }
            }
            Section(L("account.support")) {
                if let email = AppConfig.supportEmail, let url = URL(string: "mailto:\(email)") {
                    Link(email, destination: url)
                } else {
                    Text(L("account.supportMissing")).foregroundStyle(.secondary)
                }
                if let url = AppConfig.privacyPolicyURL { Link(L("account.policy"), destination: url) }
                if let url = AppConfig.termsURL { Link(L("account.terms"), destination: url) }
            }
        }
        .navigationTitle(L("account.title"))
        .task { await purchases.refreshEntitlements() }
        .manageSubscriptionsSheet(isPresented: $manageSubscriptions)
        .confirmationDialog(L("history.clearTitle"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(L("history.clear"), role: .destructive) { history.clear() }
            Button(L("common.cancel"), role: .cancel) {}
        } message: {
            Text(L("history.clearMessage"))
        }
    }

    private func deleteSession() async {
        do {
            try await PlansAPI().deleteSession()
            sessionMessage = L("account.sessionDeleted")
        } catch {
            sessionMessage = L("account.sessionFailed")
        }
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section(L("privacy.onDevice")) { Text(L("privacy.onDeviceText")) }
            Section(L("privacy.server")) { Text(L("privacy.serverText")) }
            Section(L("privacy.apple")) { Text(L("privacy.appleText")) }
            Section(L("privacy.limits")) { Text(L("privacy.limitsText")) }
        }
        .navigationTitle(L("privacy.title"))
    }
}
