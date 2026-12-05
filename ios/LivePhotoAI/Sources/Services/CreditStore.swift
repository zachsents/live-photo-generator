import Foundation
import Observation
import Security
import StoreKit

@MainActor
@Observable
final class CreditStore {
    static let productID = "com.zachsents.LivePhotoAI.credits3"

    enum SpendKind: String {
        case credit
        case redo
    }

    private(set) var credits: Int
    private(set) var redos: Int
    private(set) var product: Product?
    private(set) var isPurchasing = false
    var errorMessage: String?

    let accountToken: UUID

    init() {
        credits = 0
        redos = 0
        accountToken = AccountToken.loadOrCreate()
    }

    var packLabel: String {
        product.map { "3 + redo · \($0.displayPrice)" } ?? "3 + redo · $6.99"
    }

    func loadProduct() async {
        do {
            product = try await Product.products(for: [Self.productID]).first
            try await redeemUnfinishedTransactions()
            try await refreshBalance()
        } catch {
            errorMessage = "Could not load the credit pack: \(error.localizedDescription)"
        }
    }

    func purchasePack() async {
        guard let product else {
            await loadProduct()
            return
        }

        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase(options: [.appAccountToken(accountToken)]) {
            case .success(let verification):
                let transaction = try Self.verified(verification)
                if transaction.environment == .xcode {
                    credits += 3
                    redos += 1
                } else {
                    let balance = try await WalletAPI.shared.redeem(
                        accountToken: accountToken,
                        signedTransaction: verification.jwsRepresentation
                    )
                    apply(balance)
                }
                await transaction.finish()
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func spend(isRedo: Bool) -> SpendKind? {
        if isRedo, redos > 0 {
            redos -= 1
            return .redo
        }
        guard credits > 0 else { return nil }
        credits -= 1
        return .credit
    }

    func refund(_ kind: SpendKind) {
        switch kind {
        case .credit: credits += 1
        case .redo: redos += 1
        }
    }

    func refreshBalance(showError: Bool = false) async throws {
        do {
            apply(try await WalletAPI.shared.balance(accountToken: accountToken))
        } catch {
            if showError { errorMessage = error.localizedDescription }
            throw error
        }
    }

    private func apply(_ balance: WalletBalance) {
        credits = balance.credits
        redos = balance.redos
    }

    private func redeemUnfinishedTransactions() async throws {
        for await verification in Transaction.unfinished {
            let transaction = try Self.verified(verification)
            guard transaction.productID == Self.productID else { continue }
            if transaction.environment == .xcode {
                credits += 3
                redos += 1
            } else {
                let balance = try await WalletAPI.shared.redeem(
                    accountToken: accountToken,
                    signedTransaction: verification.jwsRepresentation
                )
                apply(balance)
            }
            await transaction.finish()
        }
    }

    private static func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let value): return value
        case .unverified: throw StoreError.failedVerification
        }
    }

    private enum StoreError: LocalizedError {
        case failedVerification

        var errorDescription: String? { "The App Store could not verify this purchase." }
    }
}

private enum AccountToken {
    private static let service = "com.zachsents.LivePhotoAI"
    private static let account = "app-account-token"

    static func loadOrCreate() -> UUID {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data,
           let value = String(data: data, encoding: .utf8),
           let uuid = UUID(uuidString: value) {
            return uuid
        }

        let uuid = UUID()
        let data = Data(uuid.uuidString.lowercased().utf8)
        let insert: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(insert as CFDictionary, nil)
        return uuid
    }
}
