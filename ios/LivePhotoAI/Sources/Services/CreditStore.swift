import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class CreditStore {
    static let productID = "com.zachsents.LivePhotoAI.credits3"

    enum SpendKind {
        case credit
        case redo
    }

    private(set) var credits: Int
    private(set) var redos: Int
    private(set) var product: Product?
    private(set) var isPurchasing = false
    private(set) var signedTransaction: String?
    var errorMessage: String?

    private let defaults = UserDefaults.standard

    init() {
        credits = defaults.integer(forKey: "creditBalance")
        redos = defaults.integer(forKey: "redoBalance")
        signedTransaction = defaults.string(forKey: "latestSignedTransaction")
    }

    var packLabel: String {
        product.map { "3 + redo · \($0.displayPrice)" } ?? "3 + redo · $6.99"
    }

    func loadProduct() async {
        do {
            product = try await Product.products(for: [Self.productID]).first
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
            switch try await product.purchase() {
            case .success(let verification):
                let transaction = try Self.verified(verification)
                signedTransaction = verification.jwsRepresentation
                credits += 3
                redos += 1
                persist()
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
            persist()
            return .redo
        }
        guard credits > 0 else { return nil }
        credits -= 1
        persist()
        return .credit
    }

    func refund(_ kind: SpendKind) {
        switch kind {
        case .credit: credits += 1
        case .redo: redos += 1
        }
        persist()
    }

    private func persist() {
        defaults.set(credits, forKey: "creditBalance")
        defaults.set(redos, forKey: "redoBalance")
        defaults.set(signedTransaction, forKey: "latestSignedTransaction")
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
