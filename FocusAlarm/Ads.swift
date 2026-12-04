@preconcurrency import GoogleMobileAds
@preconcurrency import UserMessagingPlatform
import SwiftUI

@MainActor
@Observable
final class Ads {
    private var launchIsEligible = false
    private var started = false
    private var isLoading = false
    private var interstitial: InterstitialAd?
    private(set) var privacyOptionsRequired = false
    private let unitID = Bundle.main.object(forInfoDictionaryKey: "FocusAlarmInterstitialID") as? String ?? ""

    init() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: "normalLaunchCount") + 1
        defaults.set(count, forKey: "normalLaunchCount")
        launchIsEligible = count.isMultiple(of: 3)
    }

    func prepare(premium: PremiumStore) async {
        guard !unitID.isEmpty, !isLoading, !premium.isPremium else { return }
        isLoading = true
        defer { isLoading = false }
        if !started {
            do {
                try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
                guard !Task.isCancelled, !premium.isPremium else { return }
                try await ConsentForm.loadAndPresentIfRequired(from: nil)
            } catch { /* UMP may still have valid consent from an earlier session. */ }
            privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
            guard ConsentInformation.shared.canRequestAds, !Task.isCancelled, !premium.isPremium else { return }
            MobileAds.shared.start()
            started = true
        }
        guard interstitial == nil, launchIsEligible, ConsentInformation.shared.canRequestAds,
              !Task.isCancelled, !premium.isPremium else { return }
        interstitial = try? await InterstitialAd.load(with: unitID, request: Request())
        if premium.isPremium { interstitial = nil }
    }

    func presentAfterEditing(premium: PremiumStore) {
        guard !premium.isPremium, premium.hasCheckedEntitlement, launchIsEligible,
              ConsentInformation.shared.canRequestAds, let ad = interstitial else { return }
        guard (try? ad.canPresent(from: nil)) != nil else { return }
        interstitial = nil
        launchIsEligible = false
        ad.present(from: nil)
    }

    func presentPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
        if !ConsentInformation.shared.canRequestAds { interstitial = nil }
    }
}
