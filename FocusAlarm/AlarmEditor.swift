import AVFoundation
import SwiftUI
import UIKit

struct AlarmEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var alarm: FocusAlarmRecord
    @State private var sharedPhoto: UUID?
    @State private var capture: PhotoSlot?
    @State private var review: PhotoReview?
    @State private var pendingRecapture: PhotoSlot?
    @State private var demo: PhotoReview?
    @State private var isDeleting = false
    @State private var showsTimePicker = false
    @ScaledMetric(relativeTo: .largeTitle) private var timeFontSize = 64.0
    @State private var soundPreview = SoundPreview()

    let store: AlarmStore
    let premium: PremiumStore
    let language: AppLanguage
    private let isNew: Bool

    init(store: AlarmStore, premium: PremiumStore, language: AppLanguage,
         alarm: FocusAlarmRecord, sharedPhoto: UUID?) {
        self.store = store
        self.premium = premium
        self.language = language
        isNew = !store.alarms.contains { $0.id == alarm.id }
        _alarm = State(initialValue: alarm)
        _sharedPhoto = State(initialValue: sharedPhoto)
    }

    var body: some View {
        VStack(spacing: 0) {
            FAScreenHeader(title: LocalizedStringKey(isNew ? "새 알람" : "알람 수정")) { dismiss() } trailing: {
                Button("저장") { Task { await save() } }.buttonStyle(FATextButtonStyle())
            }
            .padding(.horizontal, 12)
            .disabled(store.isBusy)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Button { showsTimePicker = true } label: {
                        Text(alarm.displayTime).tracking(2)
                            .font(.system(size: timeFontSize, weight: .light)).monospacedDigit()
                            .foregroundStyle(FA.primary)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity).padding(.vertical, 48)
                            .background(FA.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("알람 시간")
                    .accessibilityValue(alarm.displayTime)

                    weekdaysSection
                    soundSection
                    photoSection

                    VStack(alignment: .leading, spacing: 12) {
                        FASectionTitle(text: "라벨")
                        TextField("알람 이름 (선택)", text: $alarm.label)
                            .font(.system(size: 15))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                            .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(FA.surfaceVariant))
                    }

                    HStack {
                        Text("알람 활성화").font(.system(size: 16, weight: .medium)).foregroundStyle(FA.primary)
                        Spacer()
                        Toggle("알람 활성화", isOn: $alarm.enabled).toggleStyle(FASwitchStyle())
                    }

                    if !isNew {
                        Button("알람 삭제") { isDeleting = true }
                            .buttonStyle(FATextButtonStyle(color: FA.error))
                            .frame(maxWidth: .infinity)
                    }
                    if let message = store.message { FAMessage(text: message) }
                    if store.needsSettings { AppSettingsLink() }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .disabled(store.isBusy)
        }
        .background(FA.background.ignoresSafeArea())
        .interactiveDismissDisabled(store.isBusy)
        .sheet(isPresented: $showsTimePicker) {
            VStack(spacing: 8) {
                DatePicker("알람 시간", selection: time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .accessibilityLabel("알람 시간")
                Button("확인") { showsTimePicker = false }.buttonStyle(FAPrimaryButtonStyle())
            }
            .padding(24)
            .presentationDetents([.height(330), .large])
        }
        .confirmationDialog("이 알람을 삭제하시겠습니까?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                Task { if await store.delete(alarm, language: language) { dismiss() } }
            }
        }
        .fullScreenCover(item: $capture) { slot in
            PhotoMissionView(reference: nil, onSave: { data in
                do {
                    assign(try store.saveDraftPhoto(data), to: slot)
                    return true
                } catch {
                    store.message = "사진을 저장할 수 없습니다."
                    return false
                }
            })
        }
        .sheet(item: $review, onDismiss: {
            capture = pendingRecapture
            pendingRecapture = nil
        }) { item in
            VStack(spacing: 0) {
                FAScreenHeader(title: "등록된 장소 사진") { review = nil }
                    .padding(.horizontal, 12)
                ScrollView {
                    VStack(spacing: 16) {
                        if let image = UIImage(data: item.data) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 500)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .accessibilityLabel("등록된 장소 사진")
                        }
                        Button("사진 변경") { pendingRecapture = item.slot; review = nil }
                            .buttonStyle(FASecondaryButtonStyle())
                        Button("사진 삭제") { assign(nil, to: item.slot); review = nil }
                            .buttonStyle(FATextButtonStyle(color: FA.error))
                    }
                    .padding(24)
                }
            }
            .background(FA.background.ignoresSafeArea())
        }
        .fullScreenCover(item: $demo) { item in
            PhotoMissionView(reference: item.data, onSave: nil)
        }
        .onDisappear { soundPreview.stop() }
        .onChange(of: alarm.sound) { soundPreview.stop() }
    }

    private var time: Binding<Date> {
        Binding(get: {
            Calendar.autoupdatingCurrent.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: Date()) ?? Date()
        }, set: { date in
            let time = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
            alarm.hour = time.hour ?? alarm.hour
            alarm.minute = time.minute ?? alarm.minute
        })
    }

    private var weekdaysSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            FASectionTitle(text: "반복")
            HStack(spacing: 4) {
                ForEach(AlarmDay.allCases) { day in
                    let selected = alarm.days.contains(day)
                    Button {
                        if selected { alarm.days.remove(day) } else { alarm.days.insert(day) }
                    } label: {
                        Text(day.title(in: locale)).font(.system(size: 14, weight: .medium)).lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: 40, height: 40)
                            .foregroundStyle(selected ? Color.white : FA.onSurfaceVariant)
                            .background(selected ? FA.primary : FA.surface, in: Circle())
                            .overlay(Circle().strokeBorder(selected ? FA.primary : FA.surfaceVariant))
                            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            if alarm.days.isEmpty { Text("한 번만").font(.system(size: 12)).foregroundStyle(FA.onSurfaceVariant) }
        }
    }

    private var soundSection: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 12) {
                FASectionTitle(text: "알람 소리")
                HStack(spacing: 8) {
                    Menu {
                        Picker("알람 소리", selection: $alarm.sound) {
                            ForEach(AlarmTone.allCases) { tone in Text(LocalizedStringKey(tone.title)).tag(tone) }
                        }
                    } label: {
                        HStack {
                            Text(LocalizedStringKey(alarm.sound.title)).font(.system(size: 15)).foregroundStyle(FA.primary)
                            Spacer()
                            Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(FA.onSurfaceVariant)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                        .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(FA.surfaceVariant))
                    }
                    .accessibilityLabel("알람 소리")
                    Button {
                        if soundPreview.playing { soundPreview.stop() }
                        else { soundPreview.play(tone: alarm.sound, volume: alarm.volume) }
                    } label: {
                        Image(systemName: soundPreview.playing ? "stop.fill" : "play.fill")
                            .font(.system(size: 16)).foregroundStyle(FA.primary)
                            .frame(width: 52, height: 52)
                            .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(FA.surfaceVariant))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(LocalizedStringKey(soundPreview.playing ? "정지" : "미리듣기")))
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                FASectionTitle(text: "알람 볼륨")
                HStack(spacing: 10) {
                    Image(systemName: "speaker").foregroundStyle(FA.onSurfaceVariant).accessibilityHidden(true)
                    Slider(value: volumeLevel, in: 0...Double(AlarmVolume.allCases.count - 1), step: 1)
                        .tint(FA.primary)
                        .accessibilityLabel("알람 볼륨")
                        .accessibilityValue(Text(LocalizedStringKey(alarm.volume.title)))
                    Image(systemName: "speaker.wave.2").foregroundStyle(FA.onSurfaceVariant).accessibilityHidden(true)
                    Text(LocalizedStringKey(alarm.volume.title)).font(.system(size: 14)).foregroundStyle(FA.primary)
                        .frame(minWidth: 36, alignment: .trailing)
                }
                .font(.system(size: 15))
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text("실제 알람 음량은 iPhone의 시스템 설정도 따릅니다.")
                    .font(.system(size: 12)).foregroundStyle(FA.onSurfaceVariant)
            }
        }
        .onChange(of: alarm.volume) { soundPreview.stop() }
    }

    /// The three volume steps (낮게 / 중간 / 기본) as slider positions.
    private var volumeLevel: Binding<Double> {
        Binding(get: { Double(AlarmVolume.allCases.firstIndex(of: alarm.volume) ?? 0) },
                set: { value in
                    let index = min(max(Int(value.rounded()), 0), AlarmVolume.allCases.count - 1)
                    alarm.volume = AlarmVolume.allCases[index]
                })
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            FASectionTitle(text: LocalizedStringKey(premium.isPremium ? "기본 사진" : "장소 (공통)"))
            if !premium.isPremium {
                Text("무료 버전은 모든 알람이 동일한 장소를 사용합니다")
                    .font(.system(size: 12)).foregroundStyle(FA.onSurfaceVariant)
            }
            photoTile(premium.isPremium ? .base : .shared, height: 120)
            if premium.isPremium && !alarm.days.isEmpty {
                HStack(spacing: 8) {
                    FASectionTitle(text: "요일별 사진").fixedSize()
                    FAProBadge()
                    Spacer()
                }
                .padding(.top, 12)
                Text("사진이 없는 요일은 기본 사진 사용").font(.system(size: 12)).foregroundStyle(FA.onSurfaceVariant)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AlarmDay.allCases.filter(alarm.days.contains)) { day in
                            VStack(spacing: 4) {
                                photoTile(.day(day), height: 56).frame(width: 56)
                                Text(day.title(in: locale)).font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(FA.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
            if testPhoto() != nil {
                Button("사진 미션 시험하기") {
                    // Resolved at tap time so the preview matches the draft's next ring.
                    if let data = testPhoto() { demo = PhotoReview(slot: .base, data: data) }
                }
                .buttonStyle(FASecondaryButtonStyle())
            }
        }
    }

    private func testPhoto() -> Data? {
        AlarmStore.firstUsablePhoto(alarm.photoIDs(premium: premium.isPremium, sharedPhoto: sharedPhoto,
                                                   occurrence: alarm.nextOccurrence(after: Date())))
    }

    private func photoTile(_ slot: PhotoSlot, height: CGFloat) -> some View {
        let data = AlarmFiles.photo(photoID(for: slot))
        let large = height > 80
        return Button {
            soundPreview.stop()
            if let data { review = PhotoReview(slot: slot, data: data) }
            else { capture = slot }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: large ? 16 : 12, style: .continuous).fill(FA.surface)
                if let data, let image = UIImage(data: data) {
                    GeometryReader { proxy in
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    }
                    if large {
                        Color.black.opacity(0.30)
                        Text("사진 확인").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    } else {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 14))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, FA.success)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(3)
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "camera").font(.system(size: large ? 24 : 18))
                        if large { Text("장소 사진 촬영").font(.system(size: 14, weight: .medium)) }
                    }
                    .foregroundStyle(FA.onSurfaceVariant)
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: large ? 16 : 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: large ? 16 : 12, style: .continuous).strokeBorder(FA.surfaceVariant))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(LocalizedStringKey(data == nil ? "장소 사진 촬영" : "사진 확인")))
    }

    private func photoID(for slot: PhotoSlot) -> UUID? {
        switch slot {
        case .shared: sharedPhoto
        case .base: alarm.photo
        case let .day(day): alarm.dayPhotos[day]
        }
    }

    private func assign(_ id: UUID?, to slot: PhotoSlot) {
        switch slot {
        case .shared: sharedPhoto = id
        case .base: alarm.photo = id
        case let .day(day): alarm.dayPhotos[day] = id
        }
    }

    private func save() async {
        soundPreview.stop()
        alarm.label = String(alarm.label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        if await store.save(alarm, sharedPhoto: sharedPhoto, language: language) { dismiss() }
    }
}

private enum PhotoSlot: Hashable, Identifiable {
    case shared, base, day(AlarmDay)
    var id: Self { self }
}

private struct PhotoReview: Identifiable {
    var id: PhotoSlot { slot }
    let slot: PhotoSlot
    let data: Data
}

@MainActor
@Observable
private final class SoundPreview {
    private var player: AVAudioPlayer?
    private(set) var playing = false

    func play(tone: AlarmTone, volume: AlarmVolume) {
        stop()
        let name = tone.fileName(volume: volume) ?? "alarm-0-2.wav"
        guard let url = Bundle.main.url(forResource: name, withExtension: nil),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        self.player = player
        player.numberOfLoops = -1
        playing = player.play()
    }

    func stop() {
        player?.stop()
        player = nil
        playing = false
    }
}
