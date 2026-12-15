import StoreKit
import SwiftUI

@MainActor
final class PlansModel: ObservableObject {
    enum State {
        case loading
        case loaded([Plan])
        case empty
        case failed
        case notConfigured
    }

    @Published private(set) var state: State = .loading

    func load(purchases: PurchaseManager) async {
        state = .loading
        do {
            let plans = try await PlansAPI().fetchPlans()
            await purchases.loadProducts(plans.map(\.appleProductId))
            await purchases.refreshEntitlements()
            state = plans.isEmpty ? .empty : .loaded(plans)
        } catch APIError.notConfigured {
            state = .notConfigured
        } catch {
            state = .failed
        }
    }
}

struct PlansView: View {
    @EnvironmentObject private var purchases: PurchaseManager
    @StateObject private var model = PlansModel()

    var body: some View {
        List {
            switch model.state {
            case .loading:
                ProgressView(L("plans.loading"))
            case .empty:
                Text(L("plans.empty"))
            case .notConfigured:
                Text(L("plans.notConfigured"))
            case .failed:
                Text(L("plans.failed"))
                Button(L("common.retry")) { Task { await model.load(purchases: purchases) } }
            case .loaded(let plans):
                ForEach(plans) { PlanSection(plan: $0) }
            }

            Section {
                Button(L("account.restore")) { Task { await purchases.restore() } }
                Text(L("plans.terms")).font(.footnote).foregroundStyle(.secondary)
                if let url = AppConfig.termsURL { Link(L("account.terms"), destination: url) }
                if let url = AppConfig.privacyPolicyURL { Link(L("account.policy"), destination: url) }
            }
        }
        .navigationTitle(L("plans.title"))
        .task { await model.load(purchases: purchases) }
        .alert(L(purchases.notice?.key ?? "plans.title"), isPresented: Binding(
            get: { purchases.notice != nil },
            set: { if !$0 { purchases.notice = nil } }
        )) {
            Button(L("common.ok"), role: .cancel) {}
        }
    }
}

private struct PlanSection: View {
    @EnvironmentObject private var purchases: PurchaseManager
    let plan: Plan

    private var product: Product? { purchases.products[plan.appleProductId] }

    var body: some View {
        Section(plan.name.current) {
            // The App Store price is what is charged, so it wins over the server's list price.
            if let product, let subscription = product.subscription {
                Text("\(product.displayPrice) / \(periodText(subscription.subscriptionPeriod))")
                    .font(.title2.weight(.bold))
            } else {
                Text("\(plan.listPrice.formatted) / \(L("period.\(plan.period)"))").font(.title3)
                Text(L("plans.referencePrice")).font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(plan.features.current, id: \.self) { Label($0, systemImage: "checkmark") }

            if purchases.activeProductIDs.contains(plan.appleProductId) {
                Label(L("plans.active"), systemImage: "checkmark.seal.fill")
            } else if let product, product.subscription != nil {
                Button {
                    Task { await purchases.buy(product) }
                } label: {
                    if purchases.purchasingID == product.id {
                        ProgressView()
                    } else {
                        Text(L("plans.subscribe", plan.name.current))
                    }
                }
                .disabled(purchases.purchasingID != nil)
                .accessibilityLabel(L("plans.subscribe", plan.name.current))
            } else {
                Text(L("plans.unavailable")).foregroundStyle(.secondary)
            }
        }
    }

    private func periodText(_ period: Product.SubscriptionPeriod) -> String {
        let unit: String
        switch period.unit {
        case .day: unit = "day"
        case .week: unit = "week"
        case .month: unit = "month"
        case .year: unit = "year"
        @unknown default: return L("period.\(plan.period)")
        }
        return L("unit.\(unit)", period.value)
    }
}
