import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var language: AppLanguage
    @State private var isCapturing = false
    @State private var isDeleting = false
    @State private var showsPrivacy = false
    let store: AlarmStore
    let premium: PremiumStore
    let ads: Ads

    var body: some View {
        VStack(spacing: 0) {
            FAScreenHeader(title: "설정") { dismiss() }
                .padding(.horizontal, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PremiumSection(premium: premium)
                    settingsGroup("언어") {
                        ForEach(AppLanguage.allCases) { option in
                            Button {
                                language = option
                            } label: {
                                HStack {
                                    Text(LocalizedStringKey(option.title)).font(.system(size: 15)).foregroundStyle(FA.primary)
                                    Spacer()
                                    if language == option {
                                        Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(FA.primary).accessibilityHidden(true)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(language == option ? .isSelected : [])
                            if option != AppLanguage.allCases.last { Divider().overlay(FA.surfaceVariant).padding(.horizontal, 16) }
                        }
                    }
                    settingsGroup("장소 (공통)") {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("무료 버전은 모든 알람이 동일한 장소를 사용합니다")
                                .font(.system(size: 13)).foregroundStyle(FA.onSurfaceVariant)
                            HStack {
                                Button(LocalizedStringKey(store.sharedPhoto == nil ? "장소 사진 촬영" : "사진 변경")) { isCapturing = true }
                                    .buttonStyle(FATextButtonStyle())
                                Spacer()
                                if store.sharedPhoto != nil {
                                    Button("사진 삭제") { isDeleting = true }.buttonStyle(FATextButtonStyle(color: FA.error))
                                }
                            }
                            if let message = store.message { FAMessage(text: message) }
                        }
                        .padding(16)
                    }
                    settingsGroup("정보") {
                        infoRow {
                            Text("버전")
                            Spacer()
                            Text(verbatim: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                                .foregroundStyle(FA.onSurfaceVariant)
                        }
                        divider
                        Button { showsPrivacy = true } label: { infoRow { Text("개인정보 처리 안내"); Spacer(); chevron } }
                            .buttonStyle(.plain)
                        if let raw = Bundle.main.object(forInfoDictionaryKey: "FocusAlarmPrivacyPolicyURL") as? String,
                           let url = URL(string: raw), url.scheme == "https", url.host != nil {
                            divider
                            Link(destination: url) { infoRow { Text("개인정보처리방침"); Spacer(); chevron } }
                        }
                        if !premium.isPremium, let url = Self.adReportURL {
                            divider
                            Link(destination: url) { infoRow { Text("광고 신고"); Spacer(); chevron } }
                        }
                        if ads.privacyOptionsRequired {
                            divider
                            Button { Task { await ads.presentPrivacyOptions() } } label: {
                                infoRow { Text("광고 개인정보 옵션"); Spacer(); chevron }
                            }
                            .buttonStyle(.plain)
                        }
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            divider
                            Link(destination: url) { infoRow { Text("설정 열기"); Spacer(); chevron } }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
        }
        .background(FA.background.ignoresSafeArea())
        .fullScreenCover(isPresented: $isCapturing) {
            PhotoMissionView(reference: nil, onSave: { store.updateSharedPhoto($0) })
        }
        .sheet(isPresented: $showsPrivacy) { privacy }
        .confirmationDialog("사진 삭제", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("삭제", role: .destructive) { _ = store.updateSharedPhoto(nil) }
        }
        #if DEBUG
        .task { if ScreenshotDemo.scene == "capture" { isCapturing = true } }
        #endif
    }

    /// Guideline 2.5.18: users can report an inappropriate ad from inside the app.
    private static let adReportURL: URL? = {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = "erun4404@gmail.com"
        parts.queryItems = [
            URLQueryItem(name: "subject", value: "Focus Alarm - Ad report"),
            URLQueryItem(name: "body", value: "Time seen / 본 시간:\nAdvertiser or content / 광고주 또는 내용:\n"),
        ]
        return parts.url
    }()

    private var divider: some View { Divider().overlay(FA.surfaceVariant).padding(.horizontal, 16) }
    private var chevron: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(FA.disabled)
    }

    private func infoRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(content: content)
            .font(.system(size: 15)).foregroundStyle(FA.primary)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
    }

    private func settingsGroup<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            FASectionTitle(text: title)
            VStack(alignment: .leading, spacing: 0, content: content)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var privacy: some View {
        VStack(spacing: 0) {
            FAScreenHeader(title: "개인정보 처리 안내") { showsPrivacy = false }
                .padding(.horizontal, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("장소 사진과 알람은 기기에 보관됩니다. 사진 미션 영상은 기기에서 비교되며 저장되거나 전송되지 않습니다.")
                    Text("등록한 사진은 알람 설정에서 삭제할 수 있습니다. 시스템 설정에서 카메라와 알람 권한을 변경할 수 있습니다.")
                    Text("광고가 설정된 무료 버전에서는 Google 광고 SDK가 사용됩니다. 프리미엄 구매와 복원은 Apple에서 처리합니다.")
                }
                .font(.system(size: 15)).foregroundStyle(FA.primary)
                .padding(24)
            }
        }
        .background(FA.background.ignoresSafeArea())
    }
}

/// Full screen opened when the free alarm limit is reached.
struct PremiumScreen: View {
    let premium: PremiumStore
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            FAScreenHeader(title: "프리미엄", close: close)
                .padding(.horizontal, 12)
            ScrollView {
                PremiumSection(premium: premium, showsTitle: false)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
            }
        }
        .background(FA.background.ignoresSafeArea())
    }
}

/// Premium card from the Android settings screen: ★ benefits, one-time purchase note, buy and restore.
struct PremiumSection: View {
    let premium: PremiumStore
    var showsTitle = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsTitle { FASectionTitle(text: "프리미엄") }
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    benefit("무제한 알람 등록")
                    benefit("요일별 다른 장소 등록 가능")
                    benefit("광고 없음")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                status
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(FA.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .task { await premium.loadProduct() }
    }

    @ViewBuilder private var status: some View {
        if !premium.hasCheckedEntitlement {
            ProgressView("구매 내역 확인 중").font(.system(size: 13))
        } else if premium.isPremium {
            Label("프리미엄 사용 중", systemImage: "checkmark.seal.fill")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(FA.success)
        } else {
            VStack(spacing: 12) {
                Text("일회성 결제 (영구 사용)").font(.system(size: 13)).foregroundStyle(FA.onSurfaceVariant)
                if let price = premium.displayPrice {
                    Button {
                        Task { await premium.purchase() }
                    } label: {
                        HStack(spacing: 6) {
                            Text("구매하기")
                            Text(verbatim: "- \(price)")
                        }
                    }
                    .buttonStyle(FAPrimaryButtonStyle(height: 52, cornerRadius: 12))
                    .disabled(premium.isBusy)
                } else if premium.productStatus == .loading || premium.productStatus == .idle {
                    ProgressView("상품 불러오는 중").font(.system(size: 13))
                } else {
                    Text(LocalizedStringKey(premium.productStatus == .unavailable
                                           ? "이 스토어에서 상품을 찾을 수 없습니다."
                                           : "상품을 불러오지 못했습니다. 인터넷 연결을 확인해 주세요."))
                        .font(.system(size: 13)).foregroundStyle(FA.onSurfaceVariant).multilineTextAlignment(.center)
                    Button("상품 다시 불러오기") { Task { await premium.loadProduct() } }
                        .buttonStyle(FATextButtonStyle())
                        .disabled(premium.isBusy)
                }
            }
        }
        Button("구매 복원") { Task { await premium.restore() } }
            .buttonStyle(FATextButtonStyle(color: FA.onSurfaceVariant))
            .disabled(premium.isBusy)
        if premium.isBusy { ProgressView() }
        if let message = premium.message {
            Text(LocalizedStringKey(message)).font(.system(size: 13)).foregroundStyle(FA.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
    }

    private func benefit(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "star.fill").font(.system(size: 16)).foregroundStyle(FA.star).accessibilityHidden(true)
            Text(text).font(.system(size: 15)).foregroundStyle(FA.primary)
        }
    }
}
