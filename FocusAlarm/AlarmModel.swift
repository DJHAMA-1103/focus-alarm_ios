import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, ko, en, ja

    var id: Self { self }
    var title: String {
        switch self {
        case .system: "시스템 기본"
        case .ko: "한국어"
        case .en: "English"
        case .ja: "日本語"
        }
    }
    var locale: Locale { self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue) }
}

enum AlarmDay: Int, Codable, CaseIterable, Identifiable, Sendable {
    case monday = 2, tuesday, wednesday, thursday, friday, saturday, sunday = 1

    var id: Self { self }
    var weekday: Locale.Weekday {
        switch self {
        case .monday: .monday
        case .tuesday: .tuesday
        case .wednesday: .wednesday
        case .thursday: .thursday
        case .friday: .friday
        case .saturday: .saturday
        case .sunday: .sunday
        }
    }

    func title(in locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.shortStandaloneWeekdaySymbols[rawValue - 1]
    }
}

enum AlarmTone: Int, Codable, CaseIterable, Identifiable, Sendable {
    case system, dawn, chime, pulse, rise

    var id: Self { self }
    var title: String {
        switch self {
        case .system: "기본 알람음"
        case .dawn: "알람 1"
        case .chime: "알람 2"
        case .pulse: "알람 3"
        case .rise: "알람 4"
        }
    }

    func fileName(volume: AlarmVolume) -> String? {
        guard self != .system || volume != .standard else { return nil }
        return "alarm-\(rawValue)-\(volume.rawValue).wav"
    }
}

enum AlarmVolume: Int, Codable, CaseIterable, Identifiable, Sendable {
    case quiet, medium, standard

    var id: Self { self }
    var title: String {
        switch self {
        case .quiet: "낮게"
        case .medium: "중간"
        case .standard: "기본"
        }
    }
}

struct FocusAlarmRecord: Codable, Identifiable, Sendable {
    var id = UUID()
    var hour = 7
    var minute = 0
    var days: Set<AlarmDay> = []
    var enabled = true
    var label = ""
    var sound: AlarmTone = .system
    var volume: AlarmVolume = .standard
    var photo: UUID?
    var dayPhotos: [AlarmDay: UUID] = [:]

    var displayTime: String { String(format: "%02d:%02d", hour, minute) }

    func nextDate(after now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, second: 0),
                          matchingPolicy: .nextTime, repeatedTimePolicy: .first)
    }

    func photoID(premium: Bool, sharedPhoto: UUID?, at date: Date,
                 calendar: Calendar = .autoupdatingCurrent) -> UUID? {
        guard premium else { return sharedPhoto }
        for offset in 0...7 {
            guard let dayDate = calendar.date(byAdding: .day, value: -offset, to: date),
                  let weekday = AlarmDay(rawValue: calendar.component(.weekday, from: dayDate)),
                  days.contains(weekday),
                  let occurrence = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: dayDate),
                  occurrence <= date else { continue }
            return dayPhotos[weekday] ?? photo ?? sharedPhoto
        }
        return photo ?? sharedPhoto
    }
}

struct AlarmLibrary: Codable, Sendable {
    var alarms: [FocusAlarmRecord] = []
    var sharedPhoto: UUID?
}

struct PhotoMatchTracker {
    private var lastFrame: TimeInterval?
    private var holdStart: TimeInterval?
    private var smoothed: Double?

    func shouldAnalyze(at time: TimeInterval) -> Bool { lastFrame.map { time - $0 >= 0.20 } ?? true }

    mutating func update(distance: Float, at time: TimeInterval) -> (score: Int, holding: Bool, complete: Bool) {
        let score = distance.isFinite ? max(0, min(100, 100 - Double(distance) * 15 / 0.35)) : 0
        if let lastFrame, time - lastFrame > 0.8 { holdStart = nil; smoothed = nil }
        lastFrame = time
        let filtered = smoothed.map { ($0 + score) / 2 } ?? score
        smoothed = filtered
        let matching = score >= 85 && filtered >= 85
        if matching { holdStart = holdStart ?? time } else { holdStart = nil }
        return (Int(filtered.rounded()), matching, holdStart.map { time - $0 >= 1.5 } ?? false)
    }
}

enum AlarmFiles {
    static func directory() throws -> URL {
        var url = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true).appending(path: "FocusAlarm", directoryHint: .isDirectory)
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        }
        return url
    }

    static func load() throws -> AlarmLibrary {
        let url = try directory().appending(path: "alarms.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return AlarmLibrary() }
        return try JSONDecoder().decode(AlarmLibrary.self, from: Data(contentsOf: url))
    }

    static func save(_ library: AlarmLibrary) throws {
        try JSONEncoder().encode(library).write(to: directory().appending(path: "alarms.json"), options: .atomic)
    }

    static func savePhoto(_ data: Data) throws -> UUID {
        let id = UUID()
        try data.write(to: photoURL(id), options: .atomic)
        return id
    }

    static func photo(_ id: UUID?) -> Data? {
        guard let id else { return nil }
        return try? Data(contentsOf: photoURL(id))
    }

    static func removeUnreferencedPhotos(in library: AlarmLibrary) {
        guard let folder = try? directory(),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        let used = Set(library.alarms.flatMap { Array($0.dayPhotos.values) + [$0.photo].compactMap { $0 } })
            .union([library.sharedPhoto].compactMap { $0 })
        for file in files where file.pathExtension == "jpg" {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !used.contains(id) else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func photoURL(_ id: UUID) throws -> URL {
        try directory().appending(path: id.uuidString).appendingPathExtension("jpg")
    }
}
