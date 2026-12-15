import Combine
import Foundation
import StoreKit

enum PurchaseNotice: Equatable {
    case success, pending, unverified, failed

    var key: String {
        switch self {
        case .success: return "purchase.success"
        case .pending: return "purchase.pending"
        case .unverified: return "purchase.unverified"
        case .failed: return "purchase.failed"
        }
    }
}

/// Apple In-App Purchase through StoreKit 2. Success is shown only for a transaction StoreKit verified.
@MainActor
final class PurchaseManager: ObservableObject {
    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var activeProductIDs: Set<String> = []
    @Published private(set) var purchasingID: String?
    @Published var notice: PurchaseNotice?

    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await transaction.finish()
                await self?.refreshEntitlements()
            }
        }
    }

    deinit { updates?.cancel() }

    func loadProducts(_ ids: [String]) async {
        let found = (try? await Product.products(for: ids)) ?? []
        products = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func refreshEntitlements() async {
        var active: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil {
                active.insert(transaction.productID)
            }
        }
        activeProductIDs = active
    }

    func buy(_ product: Product) async {
        guard purchasingID == nil else { return }
        purchasingID = product.id
        defer { purchasingID = nil }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    notice = .unverified
                    return
                }
                await transaction.finish()
                await refreshEntitlements()
                notice = .success
            case .pending:
                notice = .pending
            case .userCancelled:
                break
            @unknown default:
                notice = .failed
            }
        } catch {
            notice = .failed
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            notice = .failed
        }
        await refreshEntitlements()
    }
}
