import Foundation
import StoreKit

actor StoreKitSubscriptionService: SubscriptionServicing {
    private let productIdentifiers: Set<String>

    init(productIdentifiers: Set<String>? = nil) {
        if let productIdentifiers {
            self.productIdentifiers = productIdentifiers
        } else if let configured = Bundle.main.object(
            forInfoDictionaryKey: "DaiQiSubscriptionProductIDs"
        ) as? [String] {
            self.productIdentifiers = Set(configured)
        } else {
            self.productIdentifiers = []
        }
    }

    func availableSubscriptions() async throws -> [SubscriptionSummary] {
        let products = try await Product.products(for: productIdentifiers)
        return products
            .filter { $0.type == .autoRenewable }
            .sorted { $0.price < $1.price }
            .map { product in
                SubscriptionSummary(
                    tier: .full,
                    productIdentifier: product.id,
                    displayName: product.displayName,
                    displayPrice: product.displayPrice,
                    expirationDate: nil
                )
            }
    }

    func currentSubscription() async throws -> SubscriptionSummary {
        var activeTransaction: Transaction?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  productIdentifiers.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if let expiration = transaction.expirationDate, expiration <= Date() { continue }
            if activeTransaction == nil
                || (transaction.expirationDate ?? .distantFuture)
                    > (activeTransaction?.expirationDate ?? .distantPast) {
                activeTransaction = transaction
            }
        }

        guard let activeTransaction else {
            return SubscriptionSummary(
                tier: .free,
                productIdentifier: nil,
                displayName: "免費版",
                displayPrice: nil,
                expirationDate: nil
            )
        }

        let products = try await Product.products(for: [activeTransaction.productID])
        let product = products.first
        return SubscriptionSummary(
            tier: .full,
            productIdentifier: activeTransaction.productID,
            displayName: product?.displayName ?? "完整功能",
            displayPrice: product?.displayPrice,
            expirationDate: activeTransaction.expirationDate
        )
    }

    func purchase(productIdentifier: String) async throws -> SubscriptionSummary {
        guard productIdentifiers.contains(productIdentifier),
              let product = try await Product.products(for: [productIdentifier]).first else {
            throw StoreKitServiceError.productUnavailable
        }

        switch try await product.purchase() {
        case .success(let verification):
            guard case .verified(let transaction) = verification else {
                throw StoreKitServiceError.unverifiedTransaction
            }
            await transaction.finish()
            return try await currentSubscription()
        case .pending:
            throw StoreKitServiceError.purchasePending
        case .userCancelled:
            throw StoreKitServiceError.userCancelled
        @unknown default:
            throw StoreKitServiceError.unknownResult
        }
    }

    func restorePurchases() async throws -> SubscriptionSummary {
        try await AppStore.sync()
        return try await currentSubscription()
    }
}

enum StoreKitServiceError: LocalizedError, Equatable {
    case productUnavailable
    case unverifiedTransaction
    case purchasePending
    case userCancelled
    case unknownResult

    var errorDescription: String? {
        switch self {
        case .productUnavailable: "App Store 尚未提供可購買的方案。"
        case .unverifiedTransaction: "交易驗證未通過，未開啟付費功能。"
        case .purchasePending: "購買正在等待核准，核准後會自動更新。"
        case .userCancelled: "已取消購買。"
        case .unknownResult: "App Store 回傳未知的購買結果。"
        }
    }
}
