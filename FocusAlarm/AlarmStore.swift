import AlarmKit
import AppIntents
import SwiftUI
import UIKit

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

    /// Live entitlement source. `nil` result means the purchase state has not been checked yet.
    /// Read at every decision point so a purchase or refund that lands during an `await` is seen at once.
    var accessSource: (@MainActor () -> Bool?)?

    private let manager = AlarmManager.shared
    private var premium: Bool? { accessSource?() }
    private var drafts: Set<UUID> = []
    private var discardDraftsWhenIdle = false
    private var refreshPending = false
    private var didCleanPhotos = false
    private var language = AppLanguage.system

    func setAccess(language: AppLanguage) async {
        self.language = language
        await refresh()
    }

    init() {
        do {
            library = try AlarmFiles.load()
        } catch {
            storageUnavailable = true
            message = "저장한 알람을 읽을 수 없습니다."
        }
        #if DEBUG
        if ScreenshotDemo.isActive {
            // Sample alarms for store screenshots; kept in memory only.
            let photo = ScreenshotDemo.samplePhoto().flatMap { try? AlarmFiles.savePhoto($0) }
            library = AlarmLibrary(alarms: ScreenshotDemo.alarms(photo: photo), sharedPhoto: photo)
            storageUnavailable = false
            message = nil
        }
        #endif
    }

    var alarms: [FocusAlarmRecord] { library.alarms }
    var sharedPhoto: UUID? { library.sharedPhoto }
    var hasResolvedAccess: Bool { premium != nil }

    func observeAlarms() async {
        if !didCleanPhotos && !storageUnavailable {
            didCleanPhotos = true
            applyPendingSharedPhoto()
            AlarmFiles.removeUnreferencedPhotos(in: library, keeping: drafts)
        }
        for await _ in manager.alarmUpdates { await refresh() }
    }

    func refresh() async {
        needsSettings = manager.authorizationState == .denied
        if isBusy { refreshPending = true; return }
        guard !storageUnavailable, manager.authorizationState == .authorized,
              let scheduled = try? manager.alarms else { return }
        alerting = Set(scheduled.filter { $0.state == .alerting }.map(\.id))
        guard let access = premium else { return }
        isBusy = true
        defer { finishChange() }
        var registered = Set(scheduled.map(\.id))
        var updated = library
        var changed = false
        for interrupted in updated.pendingAlarmChanges {
            guard premium == access else { refreshPending = true; return }
            // After the marker is written the system reservation may hold either the original or the
            // replacement configuration. Rebuild it from the saved (pre-edit) record.
            let index = updated.alarms.firstIndex { $0.id == interrupted }
            let record = index.map { updated.alarms[$0] }
            let allowed = index.map { updated.alarms[$0].enabled && (access || $0 < Self.freeLimit) } ?? false
            do {
                guard try cancelUnlessAlerting(interrupted) else { continue }
                registered.remove(interrupted)
            } catch {
                message = "알람을 변경할 수 없습니다. 다시 시도해 주세요."
                continue
            }
            if allowed, let record, record.canRecoverReservation(after: Date()) {
                do {
                    _ = try await Self.install(record, languageCode: language.rawValue, fixedDate: record.scheduledDate)
                    registered.insert(interrupted)
                } catch {
                    message = "예약된 알람을 복구할 수 없습니다. 다시 시도해 주세요."
                    continue
                }
            } else if let index {
                updated.alarms[index].enabled = false
            }
            guard premium == access else { refreshPending = true; return }
            updated.pendingAlarmChanges.remove(interrupted)
            guard persistReconciliation(updated) else { return }
        }
        let stored = Set(library.alarms.map(\.id))
        for alarm in scheduled where registered.contains(alarm.id) && !stored.contains(alarm.id)
            && !updated.pendingAlarmChanges.contains(alarm.id) {
            guard let schedule = alarm.schedule, case let .fixed(date) = schedule else { continue }
            let parts = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
            updated.alarms.append(FocusAlarmRecord(id: alarm.id, hour: parts.hour ?? 7, minute: parts.minute ?? 0,
                                                   scheduledDate: date))
            changed = true
        }
        for index in updated.alarms.indices {
            // A purchase or refund may have landed during the previous await: restart with live access.
            guard premium == access else { refreshPending = true; return }
            let alarm = updated.alarms[index]
            guard !updated.pendingAlarmChanges.contains(alarm.id) else { continue }
            let blocked = !access && index >= Self.freeLimit
            if blocked || !alarm.enabled {
                do {
                    guard try cancelUnlessAlerting(alarm.id) else { continue }
                    if alarm.enabled { updated.alarms[index].enabled = false; changed = true }
                } catch { message = "알람을 변경할 수 없습니다. 다시 시도해 주세요." }
            } else if !registered.contains(alarm.id) {
                if alarm.canRecoverReservation(after: Date()) {
                    do { _ = try await Self.install(alarm, languageCode: language.rawValue, fixedDate: alarm.scheduledDate) }
                    catch { message = "예약된 알람을 복구할 수 없습니다. 다시 시도해 주세요." }
                } else {
                    updated.alarms[index].enabled = false
                    changed = true
                }
            } else if alarm.days.isEmpty, alarm.scheduledDate == nil,
                      let schedule = scheduled.first(where: { $0.id == alarm.id })?.schedule,
                      case let .fixed(date) = schedule {
                updated.alarms[index].scheduledDate = date
                changed = true
            }
        }
        guard premium == access else { refreshPending = true; return }
        if changed { _ = persistReconciliation(updated) }
    }

    private func cancelUnlessAlerting(_ id: UUID) throws -> Bool {
        guard let alarm = try manager.alarms.first(where: { $0.id == id }) else { return true }
        guard alarm.state != .alerting else { return false }
        try manager.cancel(id: id)
        return true
    }

    func save(_ alarm: FocusAlarmRecord, sharedPhoto: UUID?, language: AppLanguage) async -> Bool {
        guard let premium else { return false }
        let previous = library.alarms.first { $0.id == alarm.id }
        guard premium || !library.requiresPremium(for: alarm.id, freeLimit: Self.freeLimit)
                || (previous != nil && !alarm.enabled) else {
            message = "무료 버전은 알람을 3개까지 등록할 수 있습니다."
            return false
        }
        var updated = library
        updated.sharedPhoto = sharedPhoto
        if let index = updated.alarms.firstIndex(where: { $0.id == alarm.id }) { updated.alarms[index] = alarm }
        else { updated.alarms.append(alarm) }
        return await apply(updated, previous: previous, replacement: alarm, language: language)
    }

    func toggle(_ alarm: FocusAlarmRecord, language: AppLanguage) async {
        var updated = alarm
        updated.enabled.toggle()
        _ = await save(updated, sharedPhoto: sharedPhoto, language: language)
    }

    func delete(_ alarm: FocusAlarmRecord, language: AppLanguage) async -> Bool {
        var updated = library
        updated.alarms.removeAll { $0.id == alarm.id }
        return await apply(updated, previous: alarm, replacement: nil, language: language)
    }

    func pinOccurrence(for request: MissionRequest) -> MissionRequest {
        var pinned = request
        guard let record = alarms.first(where: { $0.id == request.id }) else { return pinned }
        pinned.occurrence = record.latestOccurrence(at: request.date)
        if pinned.occurrence == nil, record.days.isEmpty {
            let live = try? manager.alarms.first { $0.id == request.id }
            if case let .fixed(date)? = live?.schedule, date <= request.date {
                pinned.occurrence = date
            }
        }
        return pinned
    }

    func reference(for request: MissionRequest, premium: Bool) -> Data? {
        guard let alarm = alarms.first(where: { $0.id == request.id }) else { return nil }
        return Self.firstUsablePhoto(alarm.photoIDs(premium: premium, sharedPhoto: sharedPhoto, occurrence: request.occurrence))
    }

    /// First photo in order that can be read and decoded; shared by the live mission and the editor preview.
    static func firstUsablePhoto(_ ids: [UUID]) -> Data? {
        for id in ids {
            if let data = AlarmFiles.photo(id), let image = UIImage(data: data), image.cgImage != nil { return data }
        }
        return nil
    }

    /// Queries AlarmKit directly instead of the cached `alerting` set, which a busy refresh may not have updated.
    func hasLiveAlertingAlarm() -> Bool {
        guard manager.authorizationState == .authorized else { return !alerting.isEmpty }
        guard let scheduled = try? manager.alarms else { return true }
        return scheduled.contains { $0.state == .alerting }
    }

    func saveDraftPhoto(_ data: Data) throws -> UUID {
        let id = try AlarmFiles.savePhoto(data)
        drafts.insert(id)
        return id
    }

    func discardEditorDrafts() {
        if isBusy { discardDraftsWhenIdle = true; return }
        drafts.removeAll()
        if !storageUnavailable { AlarmFiles.removeUnreferencedPhotos(in: library) }
    }

    @discardableResult
    func updateSharedPhoto(_ data: Data?) -> Bool {
        guard !storageUnavailable else { return false }
        guard isBusy || applyPendingSharedPhoto() else { return false }
        defer { AlarmFiles.removeUnreferencedPhotos(in: library, keeping: drafts) }
        do {
            let id = try data.map(AlarmFiles.savePhoto)
            if isBusy {
                try AlarmFiles.saveSharedPhotoChange(.init(photoID: id))
            } else {
                try commitSharedPhoto(id)
            }
            message = nil
            return true
        } catch {
            message = "사진을 저장할 수 없습니다."
            return false
        }
    }

    @discardableResult
    private func applyPendingSharedPhoto() -> Bool {
        do {
            guard let change = try AlarmFiles.pendingSharedPhoto() else { return true }
            if library.sharedPhoto != change.photoID { try commitSharedPhoto(change.photoID) }
            // Retire the queued change before accepting an immediate write that could supersede it.
            try AlarmFiles.clearSharedPhotoChange()
            message = nil
        } catch {
            message = "사진을 저장할 수 없습니다."
            return false
        }
        AlarmFiles.removeUnreferencedPhotos(in: library, keeping: drafts)
        return true
    }

    private func commitSharedPhoto(_ id: UUID?) throws {
        var updated = library
        updated.sharedPhoto = id
        try AlarmFiles.save(updated)
        library = updated
    }

    func stopAfterMatch(_ request: MissionRequest) -> MissionMatchResult {
        do {
            guard let live = try manager.alarms.first(where: { $0.id == request.id && $0.state == .alerting }) else {
                return .complete
            }
            guard let record = alarms.first(where: { $0.id == request.id }),
                  let expected = request.occurrence else { return .expired }
            let actual: Date?
            switch live.schedule {
            case let .fixed(date)?: actual = date
            case .relative?:
                let now = Date()
                guard Self.schedule(live.schedule, matches: record, after: now) else { return .expired }
                actual = record.latestOccurrence(at: now)
            default: actual = nil
            }
            guard actual == expected else { return .expired }
            try manager.stop(id: request.id)
            Task { await refresh() }
            return .complete
        } catch {
            return .retry
        }
    }

    private func apply(_ updated: AlarmLibrary, previous: FocusAlarmRecord?, replacement: FocusAlarmRecord?,
                       language: AppLanguage) async -> Bool {
        guard !isBusy, !storageUnavailable else { return false }
        guard let id = previous?.id ?? replacement?.id else { return false }
        if replacement?.enabled == true, library.pendingAlarmChanges.contains(id) {
            if manager.authorizationState == .notDetermined { _ = try? await Self.requestPermission() }
            await refresh()
            if !library.pendingAlarmChanges.contains(id) {
                message = "이전 알람 변경을 확인했습니다. 다시 시도해 주세요."
            } else if manager.authorizationState != .authorized {
                needsSettings = manager.authorizationState == .denied
                message = "알람 권한을 허용해 주세요."
            } else if message == nil {
                message = "알람을 변경할 수 없습니다. 다시 시도해 주세요."
            }
            return false
        }
        isBusy = true
        message = nil
        defer { finishChange(refresh: true) }

        var updated = updated
        var removed = false
        var installed = false
        var marked = false
        var previousFireDate = previous?.scheduledDate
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

            var existing: Alarm?
            if let previous, manager.authorizationState == .authorized {
                existing = try manager.alarms.first { $0.id == previous.id }
            }
            if let existing {
                guard existing.state != .alerting else {
                    message = "울리는 알람을 시스템 버튼으로 중지한 뒤 다시 시도해 주세요."
                    return false
                }
                if let schedule = existing.schedule, case let .fixed(date) = schedule { previousFireDate = date }
            }
            if premium == false, let replacement, replacement.enabled,
               library.requiresPremium(for: replacement.id, freeLimit: Self.freeLimit) {
                message = "무료 버전은 알람을 3개까지 등록할 수 있습니다."
                return false
            }
            if manager.authorizationState == .authorized {
                var interrupted = library
                if let index = interrupted.alarms.firstIndex(where: { $0.id == id }) {
                    interrupted.alarms[index].scheduledDate = previousFireDate
                }
                interrupted.pendingAlarmChanges.insert(id)
                try AlarmFiles.save(interrupted)
                library = interrupted
                marked = true
            }
            if let existing {
                guard try cancelUnlessAlerting(existing.id) else { throw AlarmScheduleError.alerting }
                removed = true
            }

            if let replacement, replacement.enabled {
                let scheduled = try await Self.install(replacement, languageCode: language.rawValue)
                installed = true
                // Access may have been revoked while installing: never commit an alarm the free tier disallows.
                if premium == false, library.requiresPremium(for: replacement.id, freeLimit: Self.freeLimit) {
                    throw AlarmScheduleError.accessChanged
                }
                if let index = updated.alarms.firstIndex(where: { $0.id == replacement.id }) {
                    if let schedule = scheduled.schedule, case let .fixed(date) = schedule {
                        updated.alarms[index].scheduledDate = date
                    } else { updated.alarms[index].scheduledDate = nil }
                }
            }
            updated.pendingAlarmChanges = library.pendingAlarmChanges
            if manager.authorizationState == .authorized {
                updated.pendingAlarmChanges.remove(id)
            } else if previous?.enabled == true {
                updated.pendingAlarmChanges.insert(id)
            }
            try AlarmFiles.save(updated)
            library = updated
            AlarmFiles.removeUnreferencedPhotos(in: updated, keeping: drafts)
            return true
        } catch {
            let accessChanged = (error as? AlarmScheduleError) == .accessChanged
            do {
                if installed, let replacement {
                    guard try cancelUnlessAlerting(replacement.id) else { throw AlarmScheduleError.alerting }
                }
                var disablePrevious = false
                if removed, let previous, !previous.days.isEmpty || previousFireDate.map({ $0 > Date() }) == true {
                    if isBlockedByFreeLimit(previous.id) {
                        disablePrevious = true
                    } else {
                        _ = try await Self.install(previous, languageCode: language.rawValue, fixedDate: previousFireDate)
                        // Re-check after the await: a downgrade may have landed while restoring.
                        if isBlockedByFreeLimit(previous.id) {
                            guard try cancelUnlessAlerting(previous.id) else { throw AlarmScheduleError.alerting }
                            disablePrevious = true
                        }
                    }
                }
                if marked || disablePrevious {
                    var restored = library
                    restored.pendingAlarmChanges.remove(id)
                    if disablePrevious, let previous,
                       let index = restored.alarms.firstIndex(where: { $0.id == previous.id }) {
                        restored.alarms[index].enabled = false
                    }
                    try AlarmFiles.save(restored)
                    library = restored
                }
            } catch {
                message = "예약된 알람을 복구할 수 없습니다. 다시 시도해 주세요."
                return false
            }
            message = accessChanged ? "무료 버전은 알람을 3개까지 등록할 수 있습니다." : "알람을 변경할 수 없습니다. 다시 시도해 주세요."
            return false
        }
    }

    private func isBlockedByFreeLimit(_ id: UUID) -> Bool {
        premium == false && library.requiresPremium(for: id, freeLimit: Self.freeLimit)
    }

    private nonisolated static func schedule(_ schedule: Alarm.Schedule?, matches record: FocusAlarmRecord,
                                             after now: Date) -> Bool {
        switch schedule {
        case let .fixed(date)?:
            guard record.days.isEmpty, let saved = record.scheduledDate else { return false }
            return abs(saved.timeIntervalSince(date)) < 1 && date > now
        case let .relative(relative)?:
            guard !record.days.isEmpty, relative.time.hour == record.hour, relative.time.minute == record.minute,
                  case let .weekly(weekdays) = relative.repeats else { return false }
            return Set(weekdays) == Set(AlarmDay.allCases.filter(record.days.contains).map(\.weekday))
        default:
            return false
        }
    }

    private func finishChange(refresh: Bool = false) {
        isBusy = false
        _ = applyPendingSharedPhoto()
        if discardDraftsWhenIdle {
            discardDraftsWhenIdle = false
            discardEditorDrafts()
        }
        if refresh || refreshPending {
            refreshPending = false
            Task { await self.refresh() }
        }
    }

    private func persistReconciliation(_ updated: AlarmLibrary) -> Bool {
        do {
            try AlarmFiles.save(updated)
            library = updated
            return true
        } catch {
            message = "알람 상태를 저장할 수 없습니다."
            return false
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
private enum AlarmScheduleError: Error, Equatable { case noFutureDate, accessChanged, alerting }
