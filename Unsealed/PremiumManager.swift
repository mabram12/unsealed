import Foundation
import StoreKit

@MainActor
final class PremiumManager: ObservableObject {
    static let productID = "com.mabram12.unsealed.premium"

    @Published private(set) var product: Product?
    @Published private(set) var purchased = false
    @Published var devUnlocked: Bool {
        didSet { UserDefaults.standard.set(devUnlocked, forKey: "devUnlocked") }
    }

    var isPremium: Bool { purchased || devUnlocked }

    var priceText: String { product?.displayPrice ?? "$4.99" }

    private var updatesTask: Task<Void, Never>?

    init() {
        devUnlocked = UserDefaults.standard.bool(forKey: "devUnlocked")
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refresh()
                }
            }
        }
        Task { await load() }
    }

    func load() async {
        if let products = try? await Product.products(for: [Self.productID]) {
            product = products.first
        }
        await refresh()
    }

    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil {
                owned = true
            }
        }
        purchased = owned
    }

    /// Returns an error message to show, or nil.
    func purchase() async -> String? {
        guard let product else {
            return "The App Store isn't reachable right now. Try again later."
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    purchased = true
                    return nil
                }
                return "The purchase couldn't be verified."
            case .userCancelled, .pending:
                return nil
            @unknown default:
                return nil
            }
        } catch {
            return error.localizedDescription
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }
}
