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
        precondition(alarm.photoID(premium: true, sharedPhoto: shared, at: monday, calendar: calendar) == mondayPhoto)
        precondition(alarm.photoID(premium: true, sharedPhoto: shared, at: nextDay, calendar: calendar) == mondayPhoto)
        let wednesday = calendar.date(byAdding: .day, value: 2, to: monday)!
        precondition(alarm.photoID(premium: true, sharedPhoto: shared, at: wednesday, calendar: calendar) == base)
        precondition(alarm.photoID(premium: false, sharedPhoto: shared, at: monday, calendar: calendar) == shared)
        let encoded = try JSONEncoder().encode(AlarmLibrary(alarms: [alarm], sharedPhoto: shared))
        let decoded = try JSONDecoder().decode(AlarmLibrary.self, from: encoded)
        precondition(decoded.alarms.first?.dayPhotos[.monday] == mondayPhoto && decoded.sharedPhoto == shared)

        var matching = PhotoMatchTracker()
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
