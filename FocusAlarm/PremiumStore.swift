import StoreKit
import Observation

@MainActor
@Observable
final class PremiumStore {
    static let productID = "focus_alarm_premium"

    private(set) var product: Product?
    private(set) var productStatus = ProductStatus.idle
    private(set) var isPremium = false
    private(set) var isBusy = false
    private(set) var hasCheckedEntitlement = false
    var message: String?
    @ObservationIgnored private var entitlementTask: Task<Bool, Never>?
    @ObservationIgnored private var productTask: Task<Void, Never>?

    enum ProductStatus { case idle, loading, available, unavailable, failed }

    /// Price for the buy button. Screenshot mode shows the Korean list price without a store connection.
    var displayPrice: String? {
        #if DEBUG
        if product == nil, ScreenshotDemo.isActive { return "₩1,900" }
        #endif
        return product?.displayPrice
    }

    func observeTransactions() async {
        for await result in Transaction.updates {
            guard case let .verified(transaction) = result, transaction.productID == Self.productID else { continue }
            await refreshEntitlement()
            await transaction.finish()
        }
    }

    /// Passes run one after another and publish in start order, so an older, slower pass can never
    /// overwrite a newer result. Returns this pass's own result.
    @discardableResult
    func refreshEntitlement() async -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-FocusAlarmForcePremium") {
            // Simulator check that a premium user sees no banner.
            isPremium = true
            hasCheckedEntitlement = true
            return true
        }
        if ScreenshotDemo.isActive {
            isPremium = ScreenshotDemo.scene == "dayPhotos"
            hasCheckedEntitlement = true
            return isPremium
        }
        #endif
        let previous = entitlementTask
        let task = Task { @MainActor [weak self] () -> Bool in
            _ = await previous?.value
            var current = false
            for await result in Transaction.currentEntitlements {
                if case let .verified(transaction) = result,
                   transaction.productID == Self.productID, transaction.revocationDate == nil, !transaction.isUpgraded {
                    current = true
                }
            }
            self?.isPremium = current
            self?.hasCheckedEntitlement = true
            return current
        }
        entitlementTask = task
        return await task.value
    }

    /// The store owns the request, so closing the sheet that started it does not cancel it, and a sheet
    /// opened meanwhile waits for the same request instead of finding a stale "loading" state.
    func loadProduct() async {
        guard product == nil else { return }
        if let productTask { return await productTask.value }
        productStatus = .loading
        let task = Task { @MainActor [weak self] in
            do {
                let loaded = try await Product.products(for: [Self.productID]).first
                self?.product = loaded
                self?.productStatus = loaded == nil ? .unavailable : .available
            } catch {
                self?.productStatus = .failed
            }
            self?.productTask = nil
        }
        productTask = task
        await task.value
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
            let restored = await refreshEntitlement()
            message = restored ? "구매를 복원했습니다." : "복원할 구매 내역이 없습니다."
        } catch {
            message = "구매를 복원할 수 없습니다."
        }
    }
}
