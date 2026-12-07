import SwiftUI
import UIKit

/// Colors and shared pieces copied from the Android app's theme (ui/theme/Color.kt) so both apps look the same.
enum FA {
    static let background = Color.white
    static let surface = Color(red: 0xF8 / 255, green: 0xF9 / 255, blue: 0xFA / 255)
    static let surfaceVariant = Color(red: 0xE9 / 255, green: 0xEC / 255, blue: 0xEF / 255)
    static let primary = Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1A / 255)
    static let onSurfaceVariant = Color(red: 0x6C / 255, green: 0x75 / 255, blue: 0x7D / 255)
    static let disabled = Color(red: 0xCE / 255, green: 0xD4 / 255, blue: 0xDA / 255)
    static let error = Color(red: 0xDC / 255, green: 0x35 / 255, blue: 0x45 / 255)
    static let success = Color(red: 0x28 / 255, green: 0xA7 / 255, blue: 0x45 / 255)
    static let warning = Color(red: 0xFF / 255, green: 0xC1 / 255, blue: 0x07 / 255)
    static let star = Color(red: 0xFF / 255, green: 0xC1 / 255, blue: 0x07 / 255)
    static let cameraBackground = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1C / 255)
    /// Readable amber for "사진 미등록" on the light card (web preview .photo-status).
    static let warningText = Color(red: 0x80 / 255, green: 0x51 / 255, blue: 0x12 / 255)
}

/// Screen header used by the editor, settings and premium screens: ✕ / centered title / optional action.
struct FAScreenHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    let close: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            Text(title).font(.system(size: 18, weight: .semibold)).foregroundStyle(FA.primary).lineLimit(1)
            HStack {
                FAIconButton(systemName: "xmark", label: "닫기", action: close)
                Spacer()
                trailing
            }
        }
        .frame(minHeight: 48)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }
}

extension FAScreenHeader where Trailing == EmptyView {
    init(title: LocalizedStringKey, close: @escaping () -> Void) {
        self.init(title: title, close: close) { EmptyView() }
    }
}

/// Plain bold text action such as "저장".
struct FATextButtonStyle: ButtonStyle {
    var color: Color = FA.primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.4)
    }
}

/// Black pill switch from the web preview and Android app.
struct FASwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? FA.primary : FA.surfaceVariant)
                Circle().fill(on ? Color.white : FA.onSurfaceVariant)
                    .frame(width: on ? 24 : 16, height: on ? 24 : 16)
                    .padding(.horizontal, on ? 4 : 8)
            }
            .frame(width: 52, height: 32)
            .animation(.snappy(duration: 0.15), value: on)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// Round translucent ✕ used on the dark camera screens.
struct FACameraCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(FA.primary.opacity(0.5), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("닫기")
    }
}

/// Small black "PRO" capsule.
struct FAProBadge: View {
    var body: some View {
        Text(verbatim: "PRO").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(FA.primary, in: Capsule())
    }
}

extension FocusAlarmRecord {
    /// "06:30" in 12-hour form, shown next to AM/PM on the alarm list.
    var displayTime12: String { String(format: "%02d:%02d", hour % 12 == 0 ? 12 : hour % 12, minute) }
    var periodText: String { hour < 12 ? "AM" : "PM" }
}

extension Set where Element == AlarmDay {
    /// 한 번만 / 매일 / 평일 / 주말, or the chosen days ("월 수 금").
    func summary(in locale: Locale) -> Text {
        let weekdays: Set<AlarmDay> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        let weekend: Set<AlarmDay> = [.saturday, .sunday]
        if isEmpty { return Text("한 번만") }
        if count == AlarmDay.allCases.count { return Text("매일") }
        if self == weekdays { return Text("평일") }
        if self == weekend { return Text("주말") }
        return Text(verbatim: AlarmDay.allCases.filter(contains).map { $0.title(in: locale) }.joined(separator: " "))
    }
}

#if DEBUG
/// Fixed sample content for App Store screenshots: launch with `-FocusAlarmScreenshotScene <scene>`.
/// Scenes: home, mission, capture, dayPhotos, editor, settings. Debug builds only; nothing is saved.
enum ScreenshotDemo {
    static let scene = UserDefaults.standard.string(forKey: "FocusAlarmScreenshotScene")
    static var isActive: Bool { scene != nil }

    static func alarms(photo: UUID?) -> [FocusAlarmRecord] {
        let all = Set(AlarmDay.allCases)
        return [
            FocusAlarmRecord(hour: 6, minute: 30, days: all, enabled: true, label: "기상 알람", photo: photo),
            FocusAlarmRecord(hour: 7, minute: 0, days: [.monday, .wednesday, .friday], enabled: true, label: "운동 알람", photo: photo),
            FocusAlarmRecord(hour: 8, minute: 0, days: [.monday, .tuesday, .wednesday, .thursday, .friday],
                             enabled: false, label: "출근 알람"),
        ]
    }

    /// A soft warm photo stand-in, like the Android store images.
    static func samplePhoto() -> Data? {
        let size = CGSize(width: 600, height: 400)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor(red: 0.62, green: 0.58, blue: 0.53, alpha: 1).cgColor,
                          UIColor(red: 0.52, green: 0.48, blue: 0.43, alpha: 1).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
        }
        return image.jpegData(compressionQuality: 0.8)
    }
}
#endif

/// Header row used by every screen: leading button, centered title, trailing button.
struct FAHeader<Leading: View, Trailing: View>: View {
    let title: LocalizedStringKey?
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            if let title {
                Text(title).font(.system(size: 18, weight: .semibold)).foregroundStyle(FA.primary)
            }
            HStack {
                leading.frame(minWidth: 48, minHeight: 48, alignment: .leading)
                Spacer()
                trailing.frame(minWidth: 48, minHeight: 48, alignment: .trailing)
            }
        }
        .padding(.top, 8)
    }
}

struct FAIconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName).font(.system(size: 20, weight: .medium)).foregroundStyle(FA.primary)
                .frame(width: 48, height: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct FASectionTitle: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text).font(.system(size: 16, weight: .semibold)).foregroundStyle(FA.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Full-width black capsule button (Android "추가" / purchase buttons).
struct FAPrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 56
    var cornerRadius: CGFloat = 28
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(FA.primary.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.35),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct FASecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(FA.primary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(FA.surfaceVariant))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension View {
    /// Light grey rounded card (Android Surface + 16dp corners).
    func faCard(padding: CGFloat = 16, radius: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FA.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    func faToggleStyle() -> some View {
        self.tint(FA.primary)
    }
}

/// Plain message line used under forms.
struct FAMessage: View {
    let text: String
    var body: some View {
        Text(LocalizedStringKey(text)).font(.system(size: 13)).foregroundStyle(FA.onSurfaceVariant)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Dark empty/result state for the camera screens.
struct FADarkState<Actions: View>: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey?
    var tint: Color = .white
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage).font(.system(size: 48, weight: .light)).foregroundStyle(tint)
            Text(title).font(.system(size: 20, weight: .semibold)).multilineTextAlignment(.center)
            if let message {
                Text(message).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            }
            actions.padding(.top, 8)
        }
        .foregroundStyle(.white)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension FADarkState where Actions == EmptyView {
    init(systemImage: String, title: LocalizedStringKey, message: LocalizedStringKey?, tint: Color = .white) {
        self.init(systemImage: systemImage, title: title, message: message, tint: tint) { EmptyView() }
    }
}

/// White capsule button for the dark camera screens.
struct FALightButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(FA.primary)
            .padding(.horizontal, 28)
            .frame(minHeight: 52)
            .background(.white.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}

/// Four corner brackets drawn over the camera, as on Android.
struct CornerBrackets: Shape {
    var length: CGFloat = 52
    var radius: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let l = min(length, rect.width / 3, rect.height / 3)
        // top-left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        // top-right
        path.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        // bottom-right
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        // bottom-left
        path.move(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        return path
    }
}
