@preconcurrency import GoogleMobileAds
@preconcurrency import UserMessagingPlatform
import AppTrackingTransparency
import SwiftUI

@MainActor
@Observable
final class Ads {
    private var started = false
    private var consentRefreshed = false
    private var isEligible = false
    private var preparation: Task<Void, Never>?
    private(set) var privacyOptionsRequired = false
    private(set) var canDisplayBanner = false
    private(set) var allowsPersonalization = false
    let unitID = Bundle.main.object(forInfoDictionaryKey: "FocusAlarmBannerID") as? String ?? ""

    private var trackingEnabled: Bool {
        Bundle.main.object(forInfoDictionaryKey: "FocusAlarmAdTrackingEnabled") as? String == "YES"
    }

    func updateEligibility(_ eligible: Bool) {
        #if DEBUG
        NSLog("FocusAlarmAds eligible=%@ unit=%@", eligible ? "yes" : "no", unitID)
        #endif
        isEligible = eligible
        if eligible {
            updateConsent()
            schedulePreparation()
        } else {
            preparation?.cancel()
        }
    }

    private var isPrepared: Bool { started && consentRefreshed }

    /// Live check before any banner request: the home screen's gates (premium, foreground, no sheet or mission,
    /// nothing ringing) arrive through `updateEligibility`, plus the SDK start and current UMP consent.
    var canRequestBanner: Bool {
        isEligible && canDisplayBanner && consentAllowsAds
    }

    /// UMP's answer, except in Debug builds launched with -FocusAlarmSkipConsent, where the simulator
    /// check skips Google's sample consent form to reach the test banner.
    private var consentAllowsAds: Bool {
        #if DEBUG
        if Self.skipsConsent { return true }
        #endif
        return ConsentInformation.shared.canRequestAds
    }

    #if DEBUG
    private static let skipsConsent = ProcessInfo.processInfo.arguments.contains("-FocusAlarmSkipConsent")
    #endif

    private func schedulePreparation() {
        guard isEligible, !unitID.isEmpty, !isPrepared, preparation == nil else { return }
        preparation = Task {
            await prepare()
            if !Task.isCancelled && !isPrepared && isEligible {
                // A failed consent update or SDK start is retried while the list stays on screen.
                try? await Task.sleep(for: .seconds(60))
            }
            let needsRetry = isEligible && !isPrepared
            preparation = nil
            if needsRetry { schedulePreparation() }
        }
    }

    private func prepare() async {
        guard !unitID.isEmpty, !isPrepared else { return }
        #if DEBUG
        if Self.skipsConsent { consentRefreshed = true }
        #endif
        if !consentRefreshed {
            do {
                try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
                // Publish the updated status before the form, so a mounted banner stops requesting at once
                // when consent is no longer sufficient.
                updateConsent()
                guard !Task.isCancelled else { return }
                try await ConsentForm.loadAndPresentIfRequired(from: nil)
                consentRefreshed = true
            } catch {
                // UMP can still permit ads using previously obtained consent; the update is retried later.
            }
        }
        guard !Task.isCancelled else { return }
        updateConsent()
        guard !started, consentAllowsAds else { return }
        if trackingEnabled && ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        guard !Task.isCancelled else { return }
        MobileAds.shared.requestConfiguration.setPublisherFirstPartyIDEnabled(false)
        _ = await MobileAds.shared.start()
        #if DEBUG
        NSLog("FocusAlarmAds SDK started, unit %@", unitID)
        #endif
        started = true
        updateConsent()
    }

    func presentPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
        updateConsent()
    }

    private func updateConsent() {
        allowsPersonalization = trackingEnabled && ATTrackingManager.trackingAuthorizationStatus == .authorized
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        canDisplayBanner = started && consentAllowsAds
        #if DEBUG
        NSLog("FocusAlarmAds started=%@ consent=%@", started ? "yes" : "no", consentAllowsAds ? "yes" : "no")
        #endif
    }
}

struct AlarmBanner: View {
    let ads: Ads
    let width: CGFloat
    let isAllowed: @MainActor () -> Bool

    var body: some View {
        let size = largeAnchoredAdaptiveBanner(width: width)
        BannerSlot(size: size, unitID: ads.unitID, allowsPersonalization: ads.allowsPersonalization,
                   canRequest: { isAllowed() && ads.canRequestBanner })
            .id(BannerConfiguration(width: width, allowsPersonalization: ads.allowsPersonalization))
    }
}

private struct BannerConfiguration: Hashable {
    let width: CGFloat
    let allowsPersonalization: Bool
}

private struct BannerSlot: View {
    let size: AdSize
    let unitID: String
    let allowsPersonalization: Bool
    let canRequest: @MainActor () -> Bool
    @State private var loaded = false

    var body: some View {
        BannerAdView(size: size, unitID: unitID, allowsPersonalization: allowsPersonalization,
                     canRequest: canRequest, loaded: $loaded)
            // The ad view always keeps its real size: the SDK rejects a request from a zero-height view.
            // The outer frame collapses the slot until an ad arrives.
            .frame(width: size.size.width, height: size.size.height)
            .frame(height: loaded ? size.size.height : 0, alignment: .top)
            .clipped()
            .padding(.top, loaded ? 16 : 0)
            .accessibilityHidden(!loaded)
            .allowsHitTesting(loaded)
    }
}

private struct BannerAdView: UIViewRepresentable {
    let size: AdSize
    let unitID: String
    let allowsPersonalization: Bool
    let canRequest: @MainActor () -> Bool
    @Binding var loaded: Bool

    func makeCoordinator() -> Coordinator { Coordinator(loaded: $loaded, canRequest: canRequest) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: size)
        banner.adUnitID = unitID
        banner.delegate = context.coordinator
        let request = Request()
        if !allowsPersonalization {
            let extras = Extras()
            extras.additionalParameters = ["npa": "1"]
            request.register(extras)
        }
        context.coordinator.request = request
        context.coordinator.loadFirstAd(in: banner)
        return banner
    }

    func updateUIView(_ view: BannerView, context: Context) {
        context.coordinator.canRequest = canRequest
        context.coordinator.loadFirstAd(in: view)
    }

    static func dismantleUIView(_ view: BannerView, coordinator: Coordinator) {
        coordinator.cancelRetry()
        view.delegate = nil
    }

    /// Retries only until the first ad arrives. After that the SDK and the ad unit's refresh setting own
    /// reloading, and a failed refresh keeps showing the previous ad.
    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        private let loaded: Binding<Bool>
        var canRequest: @MainActor () -> Bool
        var request: Request?
        private var hasLoaded = false
        private var hasRequested = false
        private var retryDelay: Duration = .seconds(30)
        private var retryTask: Task<Void, Never>?

        init(loaded: Binding<Bool>, canRequest: @escaping @MainActor () -> Bool) {
            self.loaded = loaded
            self.canRequest = canRequest
        }

        func loadFirstAd(in banner: BannerView) {
            guard !hasRequested, let request, canRequest() else { return }
            #if DEBUG
            NSLog("FocusAlarmAds banner request %@", banner.adUnitID ?? "")
            #endif
            hasRequested = true
            banner.load(request)
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            #if DEBUG
            NSLog("FocusAlarmAds banner loaded")
            #endif
            hasLoaded = true
            cancelRetry()
            retryDelay = .seconds(30)
            loaded.wrappedValue = true
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            #if DEBUG
            NSLog("FocusAlarmAds banner failed: %@", error.localizedDescription)
            #endif
            guard !hasLoaded else { return }
            cancelRetry()
            let delay = retryDelay
            retryDelay = min(retryDelay * 2, .seconds(120))
            retryTask = Task { @MainActor [weak self, weak bannerView] in
                try? await Task.sleep(for: delay)
                guard let self, !Task.isCancelled, !self.hasLoaded, let bannerView else { return }
                self.retryTask = nil
                self.hasRequested = false
                self.loadFirstAd(in: bannerView)
            }
        }

        func cancelRetry() {
            retryTask?.cancel()
            retryTask = nil
        }
    }
}
