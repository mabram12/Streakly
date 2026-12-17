import Foundation
import Observation
import StoreKit

/// Streakly Pro: a one-time, non-consumable in-app purchase handled with StoreKit 2.
///
/// To sell it on the App Store, create a non-consumable product in App Store Connect
/// with the id in `PurchaseManager.proProductID`. In Xcode you can test purchases with
/// `Config/Streakly.storekit` (Edit Scheme → Run → Options → StoreKit Configuration).
@Observable
@MainActor
final class PurchaseManager {
    static let proProductID = "com.example.streakly.pro"

    private(set) var product: Product?
    private(set) var isPro: Bool
    private(set) var isWorking = false
    var errorMessage: String?

    private let cacheKey = "streakly.isPro"
    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        isPro = UserDefaults.standard.bool(forKey: cacheKey)
    }

    /// Price label for buttons. Falls back to the planned price when the store is unreachable
    /// (for example in sideloaded builds, which can't use the App Store).
    var priceLabel: String { product?.displayPrice ?? "$4.99" }

    func start() async {
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                for await update in Transaction.updates {
                    await self?.handle(update)
                }
            }
        }
        await loadProduct()
        await refreshEntitlements()
    }

    func loadProduct() async {
        do {
            product = try await Product.products(for: [Self.proProductID]).first
        } catch {
            product = nil
        }
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.proProductID, t.revocationDate == nil {
                owned = true
            }
        }
        // Only downgrade when the store actually answered with a product, so an offline
        // launch doesn't lock out someone who already paid.
        if owned || product != nil { setPro(owned || isDeveloperUnlocked) }
    }

    func purchase() async {
        guard let product else {
            errorMessage = "The App Store isn't available right now. Purchases work once Streakly is installed from the App Store or TestFlight."
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await handle(verification)
            case .pending:
                errorMessage = "Your purchase is waiting for approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = error.localizedDescription
        }
        await refreshEntitlements()
        if !isPro { errorMessage = "No previous Streakly Pro purchase was found for this Apple ID." }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let t) = result else { return }
        if t.productID == Self.proProductID { setPro(t.revocationDate == nil) }
        await t.finish()
    }

    private func setPro(_ value: Bool) {
        isPro = value
        UserDefaults.standard.set(value, forKey: cacheKey)
    }

    // MARK: Developer unlock

    /// Sideloaded builds can't reach the App Store, so the owner can unlock Pro on their
    /// own phone with a code (Settings → About → tap the version 5 times).
    /// Change this before shipping to the App Store, or remove the feature.
    static let developerCode = "STREAKLY-DEV"
    private let devKey = "streakly.devUnlock"

    var isDeveloperUnlocked: Bool { UserDefaults.standard.bool(forKey: devKey) }

    func developerUnlock(code: String) -> Bool {
        guard code.trimmingCharacters(in: .whitespaces).uppercased() == Self.developerCode else { return false }
        UserDefaults.standard.set(true, forKey: devKey)
        setPro(true)
        return true
    }

    func developerLock() {
        UserDefaults.standard.set(false, forKey: devKey)
        setPro(false)
    }
}
