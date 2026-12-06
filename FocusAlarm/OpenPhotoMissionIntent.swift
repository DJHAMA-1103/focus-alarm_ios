import AppIntents
import Foundation
import Observation

struct OpenPhotoMissionIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "사진 미션 열기" }
    static var supportedModes: IntentModes { .foreground(.immediate) }

    @Parameter(title: "알람 ID") var alarmID: String

    init() {}

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) {
            PhotoMissionRouter.shared.open(alarmID: id)
        }
        return .result()
    }
}

@MainActor
@Observable
final class PhotoMissionRouter {
    static let shared = PhotoMissionRouter()

    private(set) var pending: MissionRequest?

    func open(alarmID: UUID) {
        pending = MissionRequest(id: alarmID, date: Date())
    }

    func takePending() -> MissionRequest? {
        defer { pending = nil }
        return pending
    }
}

struct MissionRequest: Identifiable, Equatable {
    let id: UUID
    let date: Date
    var occurrence: Date?
}
