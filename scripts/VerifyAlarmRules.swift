import Foundation

@main
struct VerifyAlarmRules {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7, minute: 5))!
        let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: monday))!
        let shared = UUID()
        let base = UUID()
        let mondayPhoto = UUID()
        let alarm = FocusAlarmRecord(hour: 7, minute: 0, days: [.monday, .wednesday], photo: base,
                                     dayPhotos: [.monday: mondayPhoto])
        precondition(alarm.nextDate(after: monday, calendar: calendar) == nextDay.addingTimeInterval(7 * 3600))
        let mondayOccurrence = alarm.latestOccurrence(at: monday, calendar: calendar)
        precondition(alarm.photoIDs(premium: true, sharedPhoto: shared, occurrence: mondayOccurrence, calendar: calendar) == [mondayPhoto, base, shared])
        precondition(alarm.latestOccurrence(at: nextDay, calendar: calendar) == mondayOccurrence)
        let wednesday = calendar.date(byAdding: .day, value: 2, to: monday)!
        let wednesdayOccurrence = alarm.latestOccurrence(at: wednesday, calendar: calendar)
        precondition(alarm.photoIDs(premium: true, sharedPhoto: shared, occurrence: wednesdayOccurrence, calendar: calendar) == [base, shared])
        precondition(alarm.photoIDs(premium: false, sharedPhoto: shared, occurrence: mondayOccurrence, calendar: calendar) == [shared])
        let wednesdaySeven = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 7, minute: 0))!
        precondition(alarm.nextOccurrence(after: monday, calendar: calendar) == wednesdaySeven)
        let mondaySix = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 6, minute: 0))!
        let mondaySeven = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7, minute: 0))!
        precondition(alarm.nextOccurrence(after: mondaySix, calendar: calendar) == mondaySeven)
        let once = FocusAlarmRecord(hour: 7, minute: 0)
        precondition(once.nextOccurrence(after: monday, calendar: calendar) == once.nextDate(after: monday, calendar: calendar))
        let mondayPreview = alarm.nextOccurrence(after: mondaySix, calendar: calendar)
        precondition(alarm.photoIDs(premium: true, sharedPhoto: shared, occurrence: mondayPreview, calendar: calendar) == [mondayPhoto, base, shared])

        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        let springSaturday = newYork.date(from: DateComponents(year: 2027, month: 3, day: 13, hour: 12))!
        let springAlarm = FocusAlarmRecord(hour: 2, minute: 30, days: [.sunday])
        let springNext = springAlarm.nextOccurrence(after: springSaturday, calendar: newYork)
        precondition(springNext != nil && newYork.component(.weekday, from: springNext!) == 1
                     && newYork.component(.day, from: springNext!) == 14)
        let fallSaturday = newYork.date(from: DateComponents(year: 2027, month: 11, day: 6, hour: 12))!
        let fallAlarm = FocusAlarmRecord(hour: 1, minute: 30, days: [.sunday])
        let firstFallOccurrence = calendar.date(from: DateComponents(year: 2027, month: 11, day: 7, hour: 5, minute: 30))!
        precondition(fallAlarm.nextOccurrence(after: fallSaturday, calendar: newYork) == firstFallOccurrence)
        let secondFallOccurrence = firstFallOccurrence.addingTimeInterval(3600)
        precondition(fallAlarm.latestOccurrence(at: secondFallOccurrence, calendar: newYork) == firstFallOccurrence)
        precondition(alarm.latestOccurrence(at: wednesday, calendar: calendar) != mondayOccurrence)
        precondition(once.latestOccurrence(at: monday, calendar: calendar) == nil)
        precondition(!once.canRecoverReservation(after: monday))
        let scheduledOnce = FocusAlarmRecord(scheduledDate: wednesdaySeven)
        precondition(scheduledOnce.canRecoverReservation(after: monday))
        precondition(!scheduledOnce.canRecoverReservation(after: wednesdaySeven))
        precondition(!scheduledOnce.canRecoverReservation(after: wednesday))
        precondition(alarm.canRecoverReservation(after: wednesday))

        var library = AlarmLibrary(alarms: [alarm, FocusAlarmRecord(), FocusAlarmRecord(), FocusAlarmRecord()])
        let firstID = library.alarms[0].id
        let fourthID = library.alarms[3].id
        precondition(!library.requiresPremium(for: firstID, freeLimit: 3))
        precondition(library.requiresPremium(for: fourthID, freeLimit: 3))
        library.alarms.removeFirst()
        precondition(!library.requiresPremium(for: fourthID, freeLimit: 3))
        let encoded = try JSONEncoder().encode(AlarmLibrary(alarms: [alarm], sharedPhoto: shared))
        let decoded = try JSONDecoder().decode(AlarmLibrary.self, from: encoded)
        precondition(decoded.alarms.first?.dayPhotos[.monday] == mondayPhoto && decoded.sharedPhoto == shared)
        precondition(decoded.interruptedChange == nil && decoded.alarms.first?.scheduledDate == nil)
        let legacyData = try JSONEncoder().encode(AlarmLibrary(interruptedChange: firstID))
        var pending = try JSONDecoder().decode(AlarmLibrary.self, from: legacyData)
        pending.pendingAlarmChanges.insert(fourthID)
        precondition(pending.pendingAlarmChanges == [firstID, fourthID])
        pending.pendingAlarmChanges.remove(firstID)
        let pendingData = try JSONEncoder().encode(pending)
        let reloaded = try JSONDecoder().decode(AlarmLibrary.self, from: pendingData)
        precondition(reloaded.pendingAlarmChanges == [fourthID])
        let deletion = try JSONEncoder().encode(AlarmFiles.SharedPhotoChange(photoID: nil))
        let decodedDeletion = try JSONDecoder().decode(AlarmFiles.SharedPhotoChange.self, from: deletion)
        precondition(decodedDeletion.photoID == nil)

        var matching = PhotoMatchTracker()
        let nearThreshold = matching.update(distance: 0.351, at: 0)
        precondition(nearThreshold.score == 84 && !nearThreshold.holding)
        matching = PhotoMatchTracker()
        let atThreshold = matching.update(distance: 0.35, at: 0)
        precondition(atThreshold.score >= 85 && atThreshold.holding)
        matching = PhotoMatchTracker()
        precondition(!matching.update(distance: 0.1, at: 0).complete)
        precondition(!matching.update(distance: 0.1, at: 0.5).complete)
        precondition(!matching.update(distance: 0.1, at: 1).complete)
        precondition(matching.update(distance: 0.1, at: 1.5).complete)
        precondition(!matching.update(distance: 1.5, at: 1.8).holding)
        precondition(!matching.update(distance: 0.1, at: 3).complete)
        precondition(!matching.update(distance: .nan, at: 3.4).holding)
        print("Alarm timing, weekday photos, persistence and match hold checks passed")
    }
}
