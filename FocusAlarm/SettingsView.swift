import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var language: AppLanguage
    @State private var isCapturing = false
    @State private var isDeleting = false
    let store: AlarmStore
    let premium: PremiumStore
    let ads: Ads

    var body: some View {
        NavigationStack {
            Form {
                Section("언어") {
                    Picker("언어", selection: $language) {
                        ForEach(AppLanguage.allCases) { option in Text(LocalizedStringKey(option.title)).tag(option) }
                    }
                }
                Section("장소 (공통)") {
                    Button(LocalizedStringKey(store.sharedPhoto == nil ? "장소 사진 촬영" : "사진 변경")) { isCapturing = true }
                    if store.sharedPhoto != nil {
                        Button("사진 삭제", role: .destructive) { isDeleting = true }
                    }
                    if let message = store.message { Text(LocalizedStringKey(message)).font(.footnote) }
                }
                PremiumSection(premium: premium)
                Section("정보") {
                    LabeledContent("버전", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    NavigationLink("개인정보 처리 안내") { privacy }
                    if let raw = Bundle.main.object(forInfoDictionaryKey: "FocusAlarmPrivacyPolicyURL") as? String,
                       let url = URL(string: raw), url.scheme == "https", url.host != nil {
                        Link("개인정보처리방침", destination: url)
                    }
                    if ads.privacyOptionsRequired {
                        Button("광고 개인정보 옵션") { Task { await ads.presentPrivacyOptions() } }
                    }
                    AppSettingsLink()
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
        }
        .fullScreenCover(isPresented: $isCapturing) {
            PhotoMissionView(reference: nil, onSave: { store.updateSharedPhoto($0) })
        }
        .confirmationDialog("사진 삭제", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("삭제", role: .destructive) { _ = store.updateSharedPhoto(nil) }
        }
    }

    private var privacy: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("장소 사진과 알람은 기기에 보관됩니다. 사진 미션 영상은 기기에서 비교되며 저장되거나 전송되지 않습니다.")
                Text("등록한 사진은 알람 설정에서 삭제할 수 있습니다. 시스템 설정에서 카메라와 알람 권한을 변경할 수 있습니다.")
                Text("광고가 설정된 무료 버전에서는 Google 광고 SDK가 사용됩니다. 프리미엄 구매와 복원은 Apple에서 처리합니다.")
            }
            .padding(24)
        }
        .navigationTitle("개인정보 처리 안내")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PremiumSection: View {
    let premium: PremiumStore

    var body: some View {
        Section("프리미엄") {
            Label("무제한 알람 등록", systemImage: "alarm")
            Label("요일별 다른 장소 등록 가능", systemImage: "photo.on.rectangle")
            Label("광고 없음", systemImage: "sparkles")
            if !premium.hasCheckedEntitlement {
                ProgressView("구매 내역 확인 중")
            } else if premium.isPremium {
                Label("프리미엄 사용 중", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
            } else {
                Text("일회성 결제 (영구 사용)").font(.footnote).foregroundStyle(.secondary)
                if let product = premium.product {
                    Button {
                        Task { await premium.purchase() }
                    } label: {
                        LabeledContent("구매하기", value: product.displayPrice)
                    }
                    .disabled(premium.isBusy)
                } else if premium.productStatus == .loading || premium.productStatus == .idle {
                    ProgressView("상품 불러오는 중")
                } else {
                    Text(LocalizedStringKey(premium.productStatus == .unavailable
                                           ? "이 스토어에서 상품을 찾을 수 없습니다."
                                           : "상품을 불러오지 못했습니다. 인터넷 연결을 확인해 주세요."))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("상품 다시 불러오기") { Task { await premium.loadProduct() } }
                        .disabled(premium.isBusy)
                }
            }
            Button("구매 복원") { Task { await premium.restore() } }.disabled(premium.isBusy)
            if premium.isBusy { ProgressView() }
            if let message = premium.message { Text(LocalizedStringKey(message)).font(.footnote).foregroundStyle(.secondary) }
        }
        .task { await premium.loadProduct() }
    }
}
