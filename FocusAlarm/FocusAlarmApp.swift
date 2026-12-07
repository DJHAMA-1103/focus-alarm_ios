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
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if store.alarms.isEmpty {
                        Text("알람이 없습니다")
                            .foregroundStyle(FA.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .containerRelativeFrame(.vertical) { height, _ in height * 0.7 }
                    }
                    ForEach(store.alarms) { alarm in alarmCard(alarm) }
                    if let message = store.message {
                        FAMessage(text: message)
                    }
                    if store.needsSettings { AppSettingsLink() }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
            }
            .background(FA.background)
            .toolbarBackground(FA.background, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("알람").font(.subheadline.weight(.semibold)).padding(.horizontal, 24).padding(.vertical, 8)
                        .foregroundStyle(.white).background(FA.primary, in: Capsule())
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { presented = .settings } label: { Image(systemName: "gearshape").foregroundStyle(FA.onSurfaceVariant) }
                        .accessibilityLabel("설정")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Button("추가") { addAlarm() }
                        .buttonStyle(FAPrimaryButtonStyle())
                        .padding(.horizontal, 24)
                        .disabled(!store.hasResolvedAccess || store.isBusy || store.storageUnavailable)
                    if canLoadAds && ads.canDisplayBanner && bannerWidth >= 320 {
                        AlarmBanner(ads: ads, width: bannerWidth) {
                            scenePhase == .active && UIApplication.shared.applicationState == .active
                                && presented == nil && mission == nil && deferredMission == nil
                                && router.pending == nil && premium.hasCheckedEntitlement && !premium.isPremium
                                && !store.hasLiveAlertingAlarm()
                        }
                    }
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(FA.background)
                .onGeometryChange(for: CGFloat.self) { floor($0.size.width) } action: { bannerWidth = $0 }
            }
        }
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
        .sheet(item: $presented, onDismiss: onHomeSheetDismissed) { screen in
            switch screen {
            case let .editor(alarm):
                AlarmEditor(store: store, premium: premium, language: language,
                            alarm: alarm, sharedPhoto: store.sharedPhoto)
            case .settings:
                SettingsView(language: $language, store: store, premium: premium, ads: ads)
            case .upgrade:
                NavigationStack {
                    ScrollView {
                        PremiumSection(premium: premium)
                            .padding(24)
                    }
                        .background(FA.background)
                        .navigationTitle("프리미엄")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("닫기") { presented = nil }
                            }
                        }
                }
            }
        }
        .fullScreenCover(item: $mission) { request in
            if premium.hasCheckedEntitlement || ProcessInfo.processInfo.arguments.contains("-photo-mission-preview") {
                let reference = store.reference(for: request, premium: premium.isPremium)
                PhotoMissionView(reference: reference, onSave: nil, onMatch: {
                    guard store.reference(for: request, premium: premium.isPremium) == reference else { return .referenceChanged }
                    return store.stopAfterMatch(request)
                })
            } else {
                ProgressView().task { await premium.refreshEntitlement() }
            }
        }
        #if DEBUG
        .task {
            let arguments = ProcessInfo.processInfo.arguments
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
        #endif
    }

    private var canLoadAds: Bool {
        scenePhase == .active && presented == nil && mission == nil && deferredMission == nil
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
        return HStack(spacing: 16) {
            Button { edit(alarm) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Group {
                        if alarm.label.isEmpty { Text("알람") } else { Text(alarm.label) }
                    }
                    .font(.caption).foregroundStyle(FA.onSurfaceVariant)
                    Text(alarm.displayTime).tracking(1).font(.system(.title, design: .default, weight: .light))
                        .monospacedDigit().foregroundStyle(alarm.enabled ? FA.primary : FA.onSurfaceVariant)
                    if alarm.days.isEmpty { Text("한 번만").font(.subheadline).foregroundStyle(.secondary) }
                    else {
                        Text(AlarmDay.allCases.filter(alarm.days.contains).map { $0.title(in: locale) }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if store.alerting.contains(alarm.id) {
                        Text("알람이 울리는 중입니다.").font(.caption).foregroundStyle(.secondary)
                    } else if isOverFreeLimit {
                        Text("프리미엄에서 다시 켤 수 있습니다.").font(.caption).foregroundStyle(.secondary)
                    } else if premium.isPremium ? (alarm.photo == nil && alarm.dayPhotos.isEmpty && store.sharedPhoto == nil) : store.sharedPhoto == nil {
                        Label("사진 미등록", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!store.hasResolvedAccess || store.isBusy)
            Toggle("알람 활성화", isOn: Binding(get: { alarm.enabled }, set: { _ in
                Task { await store.toggle(alarm, language: language) }
            }))
            .labelsHidden()
            .fixedSize()
            .tint(FA.primary)
            .disabled(!store.hasResolvedAccess || store.isBusy || store.alerting.contains(alarm.id)
                      || (isOverFreeLimit && !alarm.enabled))
        }
        .faCard(padding: 20)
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
