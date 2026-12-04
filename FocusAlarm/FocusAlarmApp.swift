import SwiftUI
import UIKit

@main
struct FocusAlarmApp: App {
    @AppStorage("appLanguage") private var language = AppLanguage.system

    var body: some Scene {
        WindowGroup {
            AlarmHomeView(language: $language)
                .environment(\.locale, language.locale)
                .tint(.primary)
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

    private let router = PhotoMissionRouter.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if store.alarms.isEmpty {
                        ContentUnavailableView("알람이 없습니다", systemImage: "alarm")
                            .padding(.top, 80)
                    }
                    ForEach(store.alarms) { alarm in alarmCard(alarm) }
                    if let message = store.message {
                        Text(LocalizedStringKey(message)).font(.footnote).foregroundStyle(.secondary)
                    }
                    if store.needsSettings { AppSettingsLink() }
                }
                .padding(24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("알람").font(.subheadline.weight(.semibold)).padding(.horizontal, 24).padding(.vertical, 8)
                        .foregroundStyle(Color(uiColor: .systemBackground)).background(.primary, in: Capsule())
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { presented = .settings } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("설정")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("추가") { addAlarm() }
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .background(.primary, in: Capsule())
                    .padding(.horizontal, 24).padding(.vertical, 8)
                    .background(.background)
                    .disabled(store.isBusy || store.storageUnavailable)
            }
        }
        .task { await store.observeAlarms() }
        .task { await premium.observeTransactions() }
        .task(id: scenePhase) {
            if scenePhase == .active { await premium.refreshEntitlement() }
        }
        .task(id: canLoadAds) { if canLoadAds { await ads.prepare(premium: premium) } }
        .onChange(of: scenePhase, initial: true) {
            guard scenePhase == .active else { return }
            store.refresh()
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
                    Form { PremiumSection(premium: premium) }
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
                PhotoMissionView(reference: store.reference(for: request, premium: premium.isPremium), onSave: nil,
                                 onMatch: { store.stopAfterMatch(id: request.id) })
            } else {
                ProgressView().task { await premium.refreshEntitlement() }
            }
        }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-photo-mission-preview") {
                router.open(alarmID: UUID())
            }
        }
        #endif
    }

    private var canLoadAds: Bool {
        scenePhase == .active && presented == nil && mission == nil && deferredMission == nil
            && router.pending == nil && store.alerting.isEmpty && premium.hasCheckedEntitlement && !premium.isPremium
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
        guard scenePhase == .active, let request = router.takePending() else { return }
        if presented != nil {
            deferredMission = request
            presented = nil
        } else {
            mission = request
        }
    }

    private func onHomeSheetDismissed() {
        let canShowAd = editorWasPresented
        editorWasPresented = false
        if canShowAd && !store.storageUnavailable { AlarmFiles.removeUnreferencedPhotos(in: store.library) }
        if let request = deferredMission {
            deferredMission = nil
            mission = request
        } else if canShowAd && canLoadAds {
            ads.presentAfterEditing(premium: premium)
        }
    }

    private func alarmCard(_ alarm: FocusAlarmRecord) -> some View {
        HStack(spacing: 16) {
            Button { edit(alarm) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if alarm.label.isEmpty { Text("알람").font(.caption).foregroundStyle(.secondary) }
                    else { Text(alarm.label).font(.caption).foregroundStyle(.secondary) }
                    Text(alarm.displayTime).font(.system(.largeTitle, design: .default, weight: .light))
                        .monospacedDigit().foregroundStyle(alarm.enabled ? Color.primary : Color.secondary)
                    if alarm.days.isEmpty { Text("한 번만").font(.subheadline).foregroundStyle(.secondary) }
                    else {
                        Text(AlarmDay.allCases.filter(alarm.days.contains).map { $0.title(in: locale) }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if store.alerting.contains(alarm.id) {
                        Text("알람이 울리는 중입니다.").font(.caption).foregroundStyle(.secondary)
                    } else if premium.isPremium ? (alarm.photo == nil && alarm.dayPhotos.isEmpty && store.sharedPhoto == nil) : store.sharedPhoto == nil {
                        Label("사진 미등록", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Toggle("알람 활성화", isOn: Binding(get: { alarm.enabled }, set: { _ in
                Task { await store.toggle(alarm, premium: premium.isPremium, language: language) }
            }))
            .labelsHidden()
            .fixedSize()
            .disabled(store.isBusy || store.alerting.contains(alarm.id))
        }
        .padding(20)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.quaternary))
    }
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
