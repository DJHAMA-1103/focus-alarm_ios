import StoreKit
import Observation

@MainActor
@Observable
final class PremiumStore {
    static let productID = "focus_alarm_premium"

    private(set) var product: Product?
    private(set) var isPremium = false
    private(set) var isBusy = false
    private(set) var hasCheckedEntitlement = false
    var message: String?

    func observeTransactions() async {
        for await result in Transaction.updates {
            guard case let .verified(transaction) = result, transaction.productID == Self.productID else { continue }
            await refreshEntitlement()
            await transaction.finish()
        }
    }

    func refreshEntitlement() async {
        var current = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(transaction) = result,
               transaction.productID == Self.productID, transaction.revocationDate == nil, !transaction.isUpgraded {
                current = true
            }
        }
        isPremium = current
        hasCheckedEntitlement = true
    }

    func loadProduct() async {
        do {
            product = try await Product.products(for: [Self.productID]).first
        } catch {
            product = nil
        }
    }

    func purchase() async {
        guard !isBusy else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        if product == nil { await loadProduct() }
        guard let product else {
            message = "프리미엄 상품을 불러올 수 없습니다."
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    message = "구매를 확인할 수 없습니다."
                    return
                }
                await refreshEntitlement()
                await transaction.finish()
            case .pending: message = "구매 승인을 기다리고 있습니다."
            case .userCancelled: break
            @unknown default: message = "구매를 확인할 수 없습니다."
            }
        } catch {
            message = "구매를 완료할 수 없습니다."
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = isPremium ? "구매를 복원했습니다." : "복원할 구매 내역이 없습니다."
        } catch {
            message = "구매를 복원할 수 없습니다."
        }
    }
}
