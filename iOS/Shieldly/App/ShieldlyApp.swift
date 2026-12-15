import SwiftUI

@main
struct ShieldlyApp: App {
    @StateObject private var history = HistoryStore()
    @StateObject private var purchases = PurchaseManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(history)
                .environmentObject(purchases)
                .task { await purchases.refreshEntitlements() }
        }
    }
}
