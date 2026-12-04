import AlarmKit
import AppIntents
import SwiftUI

@MainActor
@Observable
final class AlarmStore {
    static let freeLimit = 3

    private(set) var library = AlarmLibrary()
    private(set) var alerting: Set<UUID> = []
    private(set) var isBusy = false
    private(set) var needsSettings = false
    private(set) var storageUnavailable = false
    var message: String?

    private let manager = AlarmManager.shared

    init() {
        do {
            library = try AlarmFiles.load()
            AlarmFiles.removeUnreferencedPhotos(in: library)
        } catch {
            storageUnavailable = true
            message = "저장한 알람을 읽을 수 없습니다."
        }
    }

    var alarms: [FocusAlarmRecord] { library.alarms }
    var sharedPhoto: UUID? { library.sharedPhoto }

    func observeAlarms() async {
        for await _ in manager.alarmUpdates { refresh() }
    }

    func refresh() {
        needsSettings = manager.authorizationState == .denied
        guard !isBusy, !storageUnavailable, manager.authorizationState == .authorized,
              let scheduled = try? manager.alarms else { return }
        alerting = Set(scheduled.filter { $0.state == .alerting }.map(\.id))
        let registered = Set(scheduled.map(\.id))
        var updated = library
        // Recover alarms created by the initial prototype or registered immediately before a restart.
        let stored = Set(library.alarms.map(\.id))
        let disabled = Set(library.alarms.filter { !$0.enabled }.map(\.id))
        for alarm in scheduled where disabled.contains(alarm.id) && alarm.state != .alerting {
            do { try manager.cancel(id: alarm.id) }
            catch { message = "알람을 변경할 수 없습니다. 다시 시도해 주세요." }
        }
        for alarm in scheduled where !stored.contains(alarm.id) {
            guard let schedule = alarm.schedule, case let .fixed(date) = schedule else { continue }
            let parts = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
            updated.alarms.append(FocusAlarmRecord(id: alarm.id, hour: parts.hour ?? 7, minute: parts.minute ?? 0))
        }
        var changed = updated.alarms.count != library.alarms.count
        for index in updated.alarms.indices where updated.alarms[index].enabled && !registered.contains(updated.alarms[index].id) {
            updated.alarms[index].enabled = false
            changed = true
        }
        if changed { persistReconciliation(updated) }
    }

    func save(_ alarm: FocusAlarmRecord, sharedPhoto: UUID?, premium: Bool, language: AppLanguage) async -> Bool {
        let previous = library.alarms.first { $0.id == alarm.id }
        guard previous != nil || premium || library.alarms.count < Self.freeLimit else {
            message = "무료 버전은 알람을 3개까지 등록할 수 있습니다."
            return false
        }
        var updated = library
        updated.sharedPhoto = sharedPhoto
        if let index = updated.alarms.firstIndex(where: { $0.id == alarm.id }) { updated.alarms[index] = alarm }
        else { updated.alarms.append(alarm) }
        return await apply(updated, previous: previous, replacement: alarm, language: language)
    }

    func toggle(_ alarm: FocusAlarmRecord, premium: Bool, language: AppLanguage) async {
        var updated = alarm
        updated.enabled.toggle()
        _ = await save(updated, sharedPhoto: sharedPhoto, premium: premium, language: language)
    }

    func delete(_ alarm: FocusAlarmRecord, language: AppLanguage) async -> Bool {
        var updated = library
        updated.alarms.removeAll { $0.id == alarm.id }
        return await apply(updated, previous: alarm, replacement: nil, language: language)
    }

    func reference(for request: MissionRequest, premium: Bool) -> Data? {
        guard let alarm = alarms.first(where: { $0.id == request.id }) else { return nil }
        return AlarmFiles.photo(alarm.photoID(premium: premium, sharedPhoto: sharedPhoto, at: request.date))
    }

    func updateSharedPhoto(_ data: Data?) {
        guard !isBusy, !storageUnavailable else { return }
        do {
            var updated = library
            updated.sharedPhoto = try data.map(AlarmFiles.savePhoto)
            try AlarmFiles.save(updated)
            library = updated
            message = nil
        } catch {
            message = "사진을 저장할 수 없습니다."
        }
        AlarmFiles.removeUnreferencedPhotos(in: library)
    }

    func stopAfterMatch(id: UUID) {
        do {
            guard try manager.alarms.contains(where: { $0.id == id && $0.state == .alerting }) else { return }
            try manager.stop(id: id)
        } catch {
            message = "울리는 알람을 시스템 버튼으로 중지한 뒤 다시 시도해 주세요."
        }
        refresh()
    }

    private func apply(_ updated: AlarmLibrary, previous: FocusAlarmRecord?, replacement: FocusAlarmRecord?,
                       language: AppLanguage) async -> Bool {
        guard !isBusy, !storageUnavailable else { return false }
        isBusy = true
        message = nil
        defer {
            isBusy = false
            if !Task.isCancelled { refresh() }
        }

        var removed = false
        var installed = false
        var previousFireDate: Date?
        do {
            if replacement?.enabled == true {
                let authorization = manager.authorizationState == .notDetermined
                    ? try await Self.requestPermission() : manager.authorizationState
                guard authorization == .authorized else {
                    needsSettings = manager.authorizationState == .denied
                    message = "알람 권한을 허용해 주세요."
                    return false
                }
            }

            if let previous, manager.authorizationState == .authorized,
               let existing = try manager.alarms.first(where: { $0.id == previous.id }) {
                guard existing.state != .alerting else {
                    message = "울리는 알람을 시스템 버튼으로 중지한 뒤 다시 시도해 주세요."
                    return false
                }
                if let schedule = existing.schedule, case let .fixed(date) = schedule { previousFireDate = date }
                try manager.cancel(id: previous.id)
                removed = true
            }

            if let replacement, replacement.enabled {
                _ = try await Self.install(replacement, languageCode: language.rawValue)
                installed = true
            }
            try AlarmFiles.save(updated)
            library = updated
            AlarmFiles.removeUnreferencedPhotos(in: updated)
            return true
        } catch {
            if installed, let replacement { try? manager.cancel(id: replacement.id) }
            if removed, let previous {
                do {
                    _ = try await Self.install(previous, languageCode: language.rawValue, fixedDate: previousFireDate)
                } catch {
                    var restored = library
                    if let index = restored.alarms.firstIndex(where: { $0.id == previous.id }) {
                        restored.alarms[index].enabled = false
                    }
                    persistReconciliation(restored)
                    message = "변경에 실패해 이전 알람이 꺼졌습니다. 다시 켜 주세요."
                    return false
                }
            }
            message = "알람을 변경할 수 없습니다. 다시 시도해 주세요."
            return false
        }
    }

    private func persistReconciliation(_ updated: AlarmLibrary) {
        do {
            try AlarmFiles.save(updated)
            library = updated
        } catch {
            message = "알람 상태를 저장할 수 없습니다."
        }
    }

    private nonisolated static func requestPermission() async throws -> AlarmManager.AuthorizationState {
        try await AlarmManager.shared.requestAuthorization()
    }

    private nonisolated static func install(_ alarm: FocusAlarmRecord, languageCode: String,
                                            fixedDate: Date? = nil) async throws -> Alarm {
        let language = AppLanguage(rawValue: languageCode) ?? .system
        let schedule: Alarm.Schedule
        if alarm.days.isEmpty {
            let date = fixedDate ?? alarm.nextDate(after: Date())
            guard let date, date > Date() else { throw AlarmScheduleError.noFutureDate }
            schedule = .fixed(date)
        } else {
            let weekdays = AlarmDay.allCases.filter(alarm.days.contains).map(\.weekday)
            schedule = .relative(.init(time: .init(hour: alarm.hour, minute: alarm.minute), repeats: .weekly(weekdays)))
        }

        let open = AlarmButton(text: LocalizedStringResource("사진 미션 열기", locale: language.locale),
                               textColor: .white, systemImageName: "camera")
        let title = alarm.label.isEmpty ? LocalizedStringResource("Focus Alarm") : LocalizedStringResource("\(alarm.label)")
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = .init(title: title, secondaryButton: open, secondaryButtonBehavior: .custom)
        } else {
            let stop = AlarmButton(text: LocalizedStringResource("중지", locale: language.locale),
                                   textColor: .white, systemImageName: "stop.fill")
            alert = .init(title: title, stopButton: stop, secondaryButton: open, secondaryButtonBehavior: .custom)
        }
        let attributes = AlarmAttributes(presentation: AlarmPresentation(alert: alert),
                                         metadata: FocusAlarmMetadata(), tintColor: .orange)
        let sound = alarm.sound.fileName(volume: alarm.volume)
        let configuration = AlarmManager.AlarmConfiguration(
            countdownDuration: nil, schedule: schedule, attributes: attributes,
            secondaryIntent: OpenPhotoMissionIntent(alarmID: alarm.id),
            sound: sound.map { .named($0) } ?? .default
        )
        return try await AlarmManager.shared.schedule(id: alarm.id, configuration: configuration)
    }
}

private struct FocusAlarmMetadata: AlarmMetadata {}
private enum AlarmScheduleError: Error { case noFutureDate }
