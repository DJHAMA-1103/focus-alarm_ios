import AVFoundation
import CoreImage
import ImageIO
import SwiftUI
import UIKit
import Vision

enum MissionMatchResult: Equatable { case complete, retry, expired, referenceChanged }

struct PhotoMissionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = MissionCamera()
    @State private var status = MissionCamera.Status.loading
    @State private var candidate: Data?
    @State private var score = 0
    @State private var holding = false
    @State private var completed = false
    @State private var stopFailed = false
    @State private var expired = false
    @State private var referenceStale = false
    @State private var captureError = false
    @State private var saveFailed = false
    @ScaledMetric(relativeTo: .largeTitle) private var scoreFontSize = 56.0

    let reference: Data?
    let onSave: ((Data) -> Bool)?
    var onMatch: (() -> MissionMatchResult)? = nil

    private var isCapture: Bool { onSave != nil }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if completed {
                    FADarkState(systemImage: "checkmark.circle.fill", title: "사진 미션 완료",
                                message: "등록된 장소와 일치했습니다.", tint: FA.success) {
                        Button("확인") { dismiss() }.buttonStyle(FALightButtonStyle())
                    }
                } else if expired || referenceStale {
                    FADarkState(systemImage: "alarm", title: "사진 미션이 만료되었습니다",
                                message: "현재 울리는 알람에서 사진 미션을 다시 열어 주세요.")
                } else if stopFailed {
                    FADarkState(systemImage: "alarm", title: "알람을 중지하지 못했습니다",
                                message: "다시 시도하거나 잠금 화면의 시스템 중지 버튼을 사용해 주세요.") {
                        Button("알람 중지 다시 시도") { finishMatch() }.buttonStyle(FALightButtonStyle())
                    }
                } else if !isCapture && reference == nil {
                    FADarkState(systemImage: "photo", title: "등록된 사진이 없습니다",
                                message: "알람 설정에서 장소 사진을 등록할 수 있습니다.")
                } else if let candidate, let image = UIImage(data: candidate) {
                    candidateView(image, data: candidate)
                } else {
                    cameraContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LinearGradient(colors: [Color(white: 0.19), Color(white: 0.08)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
            FACameraCloseButton { dismiss() }
                .padding(.leading, 16)
                .padding(.top, 8)
        }
        .statusBarHidden(false)
        .onChange(of: reference) {
            score = 0
            holding = false
            stopFailed = false
            referenceStale = false
        }
        .task(id: CameraRunCondition(active: scenePhase == .active, reviewing: candidate != nil,
                                     completed: completed || stopFailed || expired || referenceStale, reference: reference)) {
            guard scenePhase == .active, candidate == nil, !completed, !stopFailed, !expired, !referenceStale,
                  isCapture || reference != nil else { return }
            #if DEBUG
            if ScreenshotDemo.isActive {
                // Store screenshots: a steady near-match without a live camera.
                status = .ready
                score = 87
                holding = true
                return
            }
            #endif
            let runID = UUID()
            let stream = AsyncStream<MissionCamera.Event>.makeStream(bufferingPolicy: .bufferingNewest(1))
            defer {
                camera.stop(runID: runID)
                stream.continuation.finish()
            }
            await startCamera(runID: runID, events: stream.continuation)
            guard !Task.isCancelled, status == .ready else { return }
            for await event in stream.stream {
                guard !Task.isCancelled else { break }
                switch event {
                case let .match(value, isHolding, isComplete):
                    score = value
                    holding = isHolding
                    if isComplete { finishMatch(); return }
                case let .capture(data):
                    candidate = data
                    captureError = data == nil
                    if data != nil { return }
                }
            }
        }
    }

    private func finishMatch() {
        let result = onMatch?() ?? .complete
        completed = result == .complete
        stopFailed = result == .retry
        expired = result == .expired
        // A changed reference without a re-render cannot restart matching here: ask to reopen the mission.
        // Cleared when a new reference arrives; an expired occurrence stays expired.
        referenceStale = result == .referenceChanged
    }

    private func candidateView(_ image: UIImage, data: Data) -> some View {
        VStack(spacing: 16) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 540)
                .accessibilityLabel("촬영한 장소 사진")
            HStack {
                Button("다시 촬영") { saveFailed = false; candidate = nil }.buttonStyle(.bordered).tint(.white)
                Button("사진 저장") {
                    if onSave?(data) == true { dismiss() }
                    else { saveFailed = true }
                }.buttonStyle(FALightButtonStyle())
            }
            if saveFailed { Text("사진을 저장할 수 없습니다.").foregroundStyle(.white) }
        }
        .padding()
    }

    @ViewBuilder private var cameraContent: some View {
        switch status {
        case .loading:
            ProgressView("카메라 준비 중").tint(.white).foregroundStyle(.white)
        case .ready:
            ZStack {
                CameraPreview(session: camera.session).accessibilityLabel("후면 카메라 미리보기")
                if let reference, let image = UIImage(data: reference) {
                    GeometryReader { proxy in
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped().opacity(0.4)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                VStack(spacing: 24) {
                    Text(LocalizedStringKey(isCapture ? "알람을 해제할 장소를 촬영하세요" : "사진과 같은 위치에서 카메라를 맞춰주세요"))
                        .font(.system(size: isCapture ? 16 : 18, weight: .medium))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, isCapture ? 20 : 24).padding(.vertical, isCapture ? 12 : 16)
                        .background(Color.black.opacity(isCapture ? 0.7 : 0.6),
                                    in: RoundedRectangle(cornerRadius: isCapture ? 24 : 16, style: .continuous))
                        .padding(.top, 72)
                        .padding(.horizontal, 16)
                    CornerBrackets().stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .aspectRatio(isCapture ? 0.9 : 1, contentMode: .fit)
                        .padding(.horizontal, 28)
                        .frame(maxHeight: .infinity)
                        .allowsHitTesting(false).accessibilityHidden(true)
                    if isCapture {
                        if captureError { Text("사진을 촬영할 수 없습니다. 다시 시도해 주세요.").font(.system(size: 13)) }
                        Button {
                            camera.takePhoto()
                        } label: {
                            Circle().fill(FA.primary).frame(width: 80, height: 80)
                                .overlay(Circle().strokeBorder(.white, lineWidth: 8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("사진 촬영")
                        .padding(.bottom, 40)
                    } else {
                        scorePanel
                    }
                }
                .foregroundStyle(.white)
            }
            .ignoresSafeArea(edges: isCapture ? [] : .bottom)
        case .denied:
            FADarkState(systemImage: "camera", title: "카메라 권한이 필요합니다",
                        message: "설정에서 Focus Alarm의 카메라 권한을 허용해 주세요.") {
                AppSettingsLink().tint(.white)
            }
        case .unavailable:
            FADarkState(systemImage: "camera", title: "카메라를 사용할 수 없습니다",
                        message: "후면 카메라가 있는 iPhone에서 확인해 주세요.")
        case .failed:
            FADarkState(systemImage: "camera", title: "카메라를 시작할 수 없습니다",
                        message: "사진 화면을 닫은 뒤 다시 열어 주세요.")
        case .invalidReference:
            FADarkState(systemImage: "photo.badge.exclamationmark", title: "기준 사진을 비교할 수 없습니다",
                        message: "알람 설정에서 장소 사진을 다시 등록해 주세요.")
        }
    }

    private var scorePanel: some View {
        let color = holding ? FA.success : (score >= 30 ? FA.warning : FA.error)
        return VStack(spacing: 12) {
            Text("\(score)%").font(.system(size: scoreFontSize, weight: .light))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(color)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.2))
                    Capsule().fill(color).frame(width: proxy.size.width * CGFloat(score) / 100)
                }
            }
            .frame(height: 8)
            .accessibilityElement()
            .accessibilityLabel("사진 일치도")
            .accessibilityValue(Text(verbatim: "\(score)%"))
            Text(LocalizedStringKey(holding ? "1.5초간 유지하세요…" : "기준 사진과 같은 구도로 맞춰주세요."))
                .font(.system(size: 14)).foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 44)
        .background(Color.black.opacity(0.75), in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
    }

    private func startCamera(runID: UUID, events: AsyncStream<MissionCamera.Event>.Continuation) async {
        status = .loading
        score = 0
        holding = false
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil else {
            status = .unavailable
            return
        }
        let authorized: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: authorized = true
        case .notDetermined: authorized = await AVCaptureDevice.requestAccess(for: .video)
        default: authorized = false
        }
        guard !Task.isCancelled else { return }
        guard authorized else { status = .denied; return }
        let result = await camera.start(reference: reference, runID: runID, events: events)
        guard !Task.isCancelled else { return }
        status = result
    }
}

private struct CameraRunCondition: Equatable {
    let active: Bool
    let reviewing: Bool
    let completed: Bool
    let reference: Data?
}

private final class MissionCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Status: Sendable { case loading, ready, denied, unavailable, failed, invalidReference }
    enum Event: Sendable {
        case match(Int, Bool, Bool)
        case capture(Data?)
    }

    // All session configuration, Vision work and sample-buffer state run on this serial queue.
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.focusalarm.ios.camera", qos: .userInitiated)
    private let output = AVCaptureVideoDataOutput()
    private let imageContext = CIContext()
    private var continuation: AsyncStream<Event>.Continuation?
    private var runID: UUID?
    private var reference: VNFeaturePrintObservation?
    private var captureNextFrame = false
    private var tracking = PhotoMatchTracker()

    func start(reference: Data?, runID: UUID, events: AsyncStream<Event>.Continuation) async -> Status {
        await withCheckedContinuation { result in
            queue.async {
                self.runID = runID
                self.continuation = events
                self.captureNextFrame = false
                result.resume(returning: self.startSession(reference: reference))
            }
        }
    }

    func takePhoto() { queue.async { self.captureNextFrame = true } }

    func stop(runID: UUID) {
        queue.async {
            guard self.runID == runID else { return }
            self.runID = nil
            self.continuation = nil
            self.captureNextFrame = false
            self.reference = nil
            self.tracking = PhotoMatchTracker()
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func startSession(reference data: Data?) -> Status {
        reference = nil
        tracking = PhotoMatchTracker()
        if let data {
            reference = try? featurePrint(using: VNImageRequestHandler(data: data))
            guard reference != nil else { return .invalidReference }
        }
        if session.inputs.isEmpty {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device) else { return .unavailable }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.sessionPreset = .high
            guard session.canAddInput(input) else { return .failed }
            session.addInput(input)
            guard session.canAddOutput(output) else {
                session.removeInput(input)
                return .failed
            }
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            session.addOutput(output)
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
        if !session.isRunning { session.startRunning() }
        return session.isRunning ? .ready : .failed
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(buffer) else { return }
        if captureNextFrame {
            captureNextFrame = false
            let image = CIImage(cvPixelBuffer: pixelBuffer)
            let side = max(image.extent.width, image.extent.height)
            let scale = min(1, 960 / max(1, side))
            let resized = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            let data = imageContext.jpegRepresentation(of: resized, colorSpace: CGColorSpaceCreateDeviceRGB(),
                                                       options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.82])
            continuation?.yield(.capture(data))
        }
        guard let reference else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard tracking.shouldAnalyze(at: now) else { return }
        var distance: Float = 2.33
        if let live = try? featurePrint(using: VNImageRequestHandler(cvPixelBuffer: pixelBuffer)) {
            try? reference.computeDistance(&distance, to: live)
        }
        let result = tracking.update(distance: distance, at: now)
        continuation?.yield(.match(result.score, result.holding, result.complete))
        if result.complete { self.reference = nil }
    }

    private func featurePrint(using handler: VNImageRequestHandler) throws -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        request.revision = VNGenerateImageFeaturePrintRequestRevision2
        request.imageCropAndScaleOption = .centerCrop
        try handler.perform([request])
        return request.results?.first
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = previewLayer.connection, connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }
}
