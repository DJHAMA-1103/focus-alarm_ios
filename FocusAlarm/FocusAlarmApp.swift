import SwiftUI
import UIKit

@main
struct FocusAlarmApp: App {
    @AppStorage("appLanguage") private var language = AppLanguage.system

    var body: some Scene {
        WindowGroup {
            AlarmHomeView(language: $language)
                .environment(\.locale, language.locale)
                .tint(FA.primary)
                .preferredColorScheme(.light)
        }
    }
}

private struct AlarmHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Binding var language: AppLanguage
    @State private var store = AlarmStore()
    @State private var premium = PremiumStore()
    @State private var ads = Ads()
    @State private var presented: HomeSheet?
    @State private var deferredMission: MissionRequest?
    @State private var mission: MissionRequest?
    @State private var editorWasPresented = false
    @State private var resumeAddAfterUpgrade = false
    @State private var bannerWidth: CGFloat = 0

    private let router = PhotoMissionRouter.shared

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(store.alarms) { alarm in alarmCard(alarm) }
                    if let message = store.message {
                        FAMessage(text: message)
                    }
                    if store.needsSettings { AppSettingsLink() }
                }
                .padding(.horizontal, 24)
            }
            .overlay {
                if store.alarms.isEmpty {
                    Text("알람이 없습니다").font(.system(size: 16)).foregroundStyle(FA.onSurfaceVariant)
                        .fixedSize()
                }
            }
            VStack(spacing: 0) {
                Button("추가") { addAlarm() }
                    .buttonStyle(FAPrimaryButtonStyle())
                    .disabled(!store.hasResolvedAccess || store.isBusy || store.storageUnavailable)
                    .padding(.horizontal, 24)
                if canLoadAds && ads.canDisplayBanner && bannerWidth >= 320 {
                    AlarmBanner(ads: ads, width: bannerWidth) {
                        scenePhase == .active && UIApplication.shared.applicationState == .active
                            && presented == nil && mission == nil && deferredMission == nil
                            && router.pending == nil && premium.hasCheckedEntitlement && !premium.isPremium
                            && !store.hasLiveAlertingAlarm()
                    }
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { floor($0.size.width) } action: {
                bannerWidth = $0
                #if DEBUG
                NSLog("FocusAlarmAds banner width=%.0f", Double($0))
                #endif
            }
        }
        .background(FA.background.ignoresSafeArea())
        .task { await store.observeAlarms() }
        .task { await premium.observeTransactions() }
        .task(id: scenePhase) {
            if scenePhase == .active {
                await premium.refreshEntitlement()
                await store.refresh()
            }
        }
        .task(id: accessState) {
            store.accessSource = { [premium] in premium.hasCheckedEntitlement ? premium.isPremium : nil }
            await store.setAccess(language: accessState.language)
        }
        .onChange(of: premium.isPremium) { _, isPremium in
            // A purchase from the free-limit sheet continues into adding the alarm.
            guard isPremium, case .upgrade? = presented else { return }
            resumeAddAfterUpgrade = true
            presented = nil
        }
        .onChange(of: canLoadAds, initial: true) { _, eligible in ads.updateEligibility(eligible) }
        .onChange(of: scenePhase, initial: true) {
            guard scenePhase == .active else { return }
            receiveMission()
        }
        .onChange(of: router.pending) { receiveMission() }
        .fullScreenCover(item: $presented, onDismiss: onHomeSheetDismissed) { screen in
            switch screen {
            case let .editor(alarm):
                AlarmEditor(store: store, premium: premium, language: language,
                            alarm: alarm, sharedPhoto: store.sharedPhoto)
            case .settings:
                SettingsView(language: $language, store: store, premium: premium, ads: ads)
            case .upgrade:
                PremiumScreen(premium: premium) { presented = nil }
            }
        }
        .background {
            // A separate host so the mission cover never competes with the screen cover above.
            Color.clear
                .fullScreenCover(item: $mission) { request in
                    if premium.hasCheckedEntitlement || isMissionPreview {
                        let reference = store.reference(for: request, premium: premium.isPremium)
                        PhotoMissionView(reference: reference, onSave: nil, onMatch: {
                            guard store.reference(for: request, premium: premium.isPremium) == reference else { return .referenceChanged }
                            return store.stopAfterMatch(request)
                        })
                    } else {
                        ProgressView().task { await premium.refreshEntitlement() }
                    }
                }
        }
        #if DEBUG
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            switch ScreenshotDemo.scene ?? "" {
            case "mission":
                if let first = store.alarms.first { router.open(alarmID: first.id) }
            case "capture":
                presented = .settings
            case "dayPhotos":
                if let first = store.alarms.first { edit(first) }
            case "editor":
                edit(FocusAlarmRecord(hour: 6, minute: 30, days: [.monday, .tuesday, .wednesday, .thursday, .friday]))
            case "settings":
                presented = .settings
            default:
                if arguments.contains("-photo-mission-preview") {
                    router.open(alarmID: UUID())
                } else if arguments.contains("-alarm-editor-preview") {
                    edit(FocusAlarmRecord(hour: 7, minute: 0))
                } else if arguments.contains("-settings-preview") {
                    presented = .settings
                } else if arguments.contains("-premium-preview") {
                    presented = .upgrade
                }
            }
        }
        #endif
    }

    private var isMissionPreview: Bool {
        #if DEBUG
        if ScreenshotDemo.isActive { return true }
        #endif
        return ProcessInfo.processInfo.arguments.contains("-photo-mission-preview")
    }

    /// 48pt spacer, the black "알람" tab and the settings gear, as on the web preview.
    private var header: some View {
        HStack {
            Color.clear.frame(width: 48, height: 48)
            Spacer()
            Text("알람").font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                .padding(.horizontal, 24).padding(.vertical, 10)
                .background(FA.primary, in: Capsule())
            Spacer()
            Button { presented = .settings } label: {
                Image(systemName: "gearshape").font(.system(size: 22)).foregroundStyle(FA.onSurfaceVariant)
                    .frame(width: 48, height: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("설정")
        }
        .padding(.horizontal, 24)
        .padding(.top, 13)
        .padding(.bottom, 32)
    }

    private var canLoadAds: Bool {
        #if DEBUG
        if ScreenshotDemo.isActive { return false }
        #endif
        return scenePhase == .active && presented == nil && mission == nil && deferredMission == nil
            && router.pending == nil && store.alerting.isEmpty && premium.hasCheckedEntitlement && !premium.isPremium
    }

    private var accessState: AlarmAccess {
        AlarmAccess(premium: premium.hasCheckedEntitlement ? premium.isPremium : nil, language: language)
    }

    private func addAlarm() {
        store.message = nil
        if !premium.isPremium && store.alarms.count >= AlarmStore.freeLimit {
            presented = .upgrade
        } else {
            let time = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: Date().addingTimeInterval(120))
            edit(FocusAlarmRecord(hour: time.hour ?? 7, minute: time.minute ?? 0))
        }
    }

    private func edit(_ alarm: FocusAlarmRecord) {
        store.message = nil
        editorWasPresented = true
        presented = .editor(alarm)
    }

    private func receiveMission() {
        guard scenePhase == .active, let pending = router.takePending() else { return }
        let request = store.pinOccurrence(for: pending)
        if presented != nil {
            deferredMission = request
            presented = nil
        } else {
            mission = request
        }
    }

    private func onHomeSheetDismissed() {
        let shouldDiscardDrafts = editorWasPresented
        editorWasPresented = false
        if shouldDiscardDrafts { store.discardEditorDrafts() }
        let shouldResumeAdd = resumeAddAfterUpgrade
        resumeAddAfterUpgrade = false
        if let request = deferredMission {
            deferredMission = nil
            mission = request
        } else if shouldResumeAdd, mission == nil, router.pending == nil, !store.hasLiveAlertingAlarm() {
            addAlarm()
        }
    }

    private func alarmCard(_ alarm: FocusAlarmRecord) -> some View {
        let isOverFreeLimit = premium.hasCheckedEntitlement && !premium.isPremium
            && store.library.requiresPremium(for: alarm.id, freeLimit: AlarmStore.freeLimit)
        return HStack(spacing: 8) {
            Button { edit(alarm) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if alarm.label.isEmpty { Text("알람") } else { Text(alarm.label) }
                    }
                    .font(.system(size: 12)).foregroundStyle(FA.onSurfaceVariant)
                    Text(verbatim: "\(alarm.displayTime12) \(alarm.periodText)")
                        .font(.system(size: 28, weight: .light)).tracking(1).monospacedDigit()
                        .foregroundStyle(alarm.enabled ? FA.primary : FA.disabled)
                        .lineLimit(1)
                    alarm.days.summary(in: locale).font(.system(size: 14)).foregroundStyle(FA.onSurfaceVariant)
                    Group {
                        if store.alerting.contains(alarm.id) {
                            Text("알람이 울리는 중입니다.").foregroundStyle(FA.onSurfaceVariant)
                        } else if isOverFreeLimit {
                            Text("프리미엄에서 다시 켤 수 있습니다.").foregroundStyle(FA.onSurfaceVariant)
                        } else if premium.isPremium ? (alarm.photo == nil && alarm.dayPhotos.isEmpty && store.sharedPhoto == nil) : store.sharedPhoto == nil {
                            Label("사진 미등록", systemImage: "exclamationmark.triangle").foregroundStyle(FA.warningText)
                        }
                    }
                    .font(.system(size: 12))
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!store.hasResolvedAccess || store.isBusy)
            Toggle("알람 활성화", isOn: Binding(get: { alarm.enabled }, set: { _ in
                Task { await store.toggle(alarm, language: language) }
            }))
            .toggleStyle(FASwitchStyle())
            .disabled(!store.hasResolvedAccess || store.isBusy || store.alerting.contains(alarm.id)
                      || (isOverFreeLimit && !alarm.enabled))
        }
        .padding(20)
        .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct AlarmAccess: Equatable {
    let premium: Bool?
    let language: AppLanguage
}

private enum HomeSheet: Identifiable {
    case editor(FocusAlarmRecord), settings, upgrade

    var id: String {
        switch self {
        case let .editor(alarm): alarm.id.uuidString
        case .settings: "settings"
        case .upgrade: "upgrade"
        }
    }
}

struct AppSettingsLink: View {
    var body: some View {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            Link("설정 열기", destination: url)
        }
    }
}
