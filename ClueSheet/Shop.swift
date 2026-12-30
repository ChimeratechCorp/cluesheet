import Foundation
import Observation
import StoreKit

/// What the player can buy: only Custom Game, once. The price isn't in the
/// code. It comes from the App Store, or from Products.storekit when the app
/// runs from Xcode, where buying is a test and costs nothing.
@MainActor
@Observable
final class Shop {
    static let customGameID = "com.chimeratech.cluesheet.customgame"
    private static let ownedKey = "ownsCustomGame"

    /// Remembered, so it's right from the first frame and without a signal.
    private(set) var hasCustomGame = UserDefaults.standard.bool(forKey: ownedKey)
    /// Nil until the store has answered.
    private(set) var customGame: Product?
    private(set) var isLoading = false

    init() {
        // A purchase can also finish later or on another device, or be refunded.
        Task { [weak self] in
            for await update in Transaction.updates { await self?.take(update) }
        }
        Task { [weak self] in await self?.load() }
    }

    func load() async {
        guard customGame == nil, !isLoading else { return }
        isLoading = true
        customGame = try? await Product.products(for: [Self.customGameID]).first
        isLoading = false
        await checkOwned()
    }

    /// Returns what to tell the player, if anything.
    func finish(_ result: Product.PurchaseResult) async -> String? {
        switch result {
        case .success(let purchase):
            await take(purchase)
            return hasCustomGame ? nil : "The purchase couldn't be verified. Try Restore Purchase."
        case .pending: return "Waiting for approval. Custom Game unlocks as soon as it's approved."
        case .userCancelled: return nil
        @unknown default: return nil
        }
    }

    /// For a new phone, or after deleting the app.
    func restore() async -> String? {
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return nil
        } catch {
            return "Couldn't reach the App Store. Try again in a moment."
        }
        await load()
        await checkOwned()
        return hasCustomGame ? nil : "No purchase found for this Apple Account."
    }

    private func take(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let purchase) = result else { return }
        if purchase.productID == Self.customGameID { remember(purchase.revocationDate == nil) }
        await purchase.finish()
    }

    private func checkOwned() async {
        var isOwned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let purchase) = result, purchase.productID == Self.customGameID { isOwned = true }
        }
        // Only a store that knows Custom Game can say it isn't owned.
        // Otherwise a lost signal would lock it again.
        if isOwned || customGame != nil { remember(isOwned) }
    }

    private func remember(_ isOwned: Bool) {
        hasCustomGame = isOwned
        UserDefaults.standard.set(isOwned, forKey: Self.ownedKey)
    }
}
