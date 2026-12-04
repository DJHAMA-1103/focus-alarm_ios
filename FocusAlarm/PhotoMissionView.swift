import AVFoundation
import CoreImage
import SwiftUI
import UIKit
import Vision

struct PhotoMissionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = MissionCamera()
    @State private var status = MissionCamera.Status.loading
    @State private var candidate: Data?
    @State private var score = 0
    @State private var holding = false
    @State private var completed = false
    @State private var captureError = false

    let reference: Data?
    let onSave: ((Data) -> Void)?
    var onMatch: (() -> Void)? = nil

    private var isCapture: Bool { onSave != nil }

    var body: some View {
        NavigationStack {
            Group {
                if completed {
                    ContentUnavailableView {
                        Label("사진 미션 완료", systemImage: "checkmark.circle.fill")
                    } description: {
                        Text("등록된 장소와 일치했습니다.")
                    } actions: {
                        Button("확인") { dismiss() }
                            .buttonStyle(.borderedProminent)
                    }
                } else if !isCapture && reference == nil {
                    ContentUnavailableView("등록된 사진이 없습니다", systemImage: "photo",
                                           description: Text("알람 설정에서 장소 사진을 등록할 수 있습니다."))
                } else if let candidate, let image = UIImage(data: candidate) {
                    candidateView(image, data: candidate)
                } else {
                    cameraContent
                }
            }
            .navigationTitle(LocalizedStringKey(isCapture ? "장소 사진 촬영" : "사진 미션"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
            }
        }
        .task(id: CameraRunCondition(active: scenePhase == .active, reviewing: candidate != nil, completed: completed)) {
            guard scenePhase == .active, candidate == nil, !completed, isCapture || reference != nil else {
                camera.stop()
                return
            }
            await startCamera()
        }
        .task {
            for await event in camera.events {
                guard scenePhase == .active, candidate == nil, !completed else { continue }
                switch event {
                case let .match(value, isHolding, isComplete):
                    score = value
                    holding = isHolding
                    completed = isComplete
                    if isComplete { onMatch?() }
                case let .capture(data):
                    candidate = data
                    captureError = data == nil
                }
            }
        }
        .onDisappear { camera.stop() }
    }

    private func candidateView(_ image: UIImage, data: Data) -> some View {
        VStack(spacing: 16) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 540)
                .accessibilityLabel("촬영한 장소 사진")
            HStack {
                Button("다시 촬영") { candidate = nil }.buttonStyle(.bordered)
                Button("사진 저장") { onSave?(data); dismiss() }.buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }

    @ViewBuilder private var cameraContent: some View {
        switch status {
        case .loading:
            ProgressView("카메라 준비 중")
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
                VStack {
                    Text(LocalizedStringKey(isCapture ? "등록할 장소를 촬영하세요" : "사진과 같은 위치에서 카메라를 맞춰주세요"))
                        .font(.headline).multilineTextAlignment(.center).padding(14)
                        .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 16))
                        .padding()
                    Spacer()
                    if isCapture {
                        if captureError { Text("사진을 촬영할 수 없습니다. 다시 시도해 주세요.") }
                        Button {
                            camera.takePhoto()
                        } label: {
                            Image(systemName: "circle.inset.filled").font(.system(size: 76))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("사진 촬영")
                        .padding(.bottom, 26)
                    } else {
                        scorePanel
                    }
                }
                .foregroundStyle(.white)
            }
            .background(.black)
        case .denied:
            ContentUnavailableView {
                Label("카메라 권한이 필요합니다", systemImage: "camera")
            } description: {
                Text("설정에서 Focus Alarm의 카메라 권한을 허용해 주세요.")
            } actions: {
                AppSettingsLink()
            }
        case .unavailable:
            ContentUnavailableView("카메라를 사용할 수 없습니다", systemImage: "camera",
                                   description: Text("후면 카메라가 있는 iPhone에서 확인해 주세요."))
        case .failed:
            ContentUnavailableView("카메라를 시작할 수 없습니다", systemImage: "camera",
                                   description: Text("사진 화면을 닫은 뒤 다시 열어 주세요."))
        case .invalidReference:
            ContentUnavailableView("기준 사진을 비교할 수 없습니다", systemImage: "photo.badge.exclamationmark",
                                   description: Text("알람 설정에서 장소 사진을 다시 등록해 주세요."))
        }
    }

    private var scorePanel: some View {
        let color: Color = holding ? .green : (score >= 30 ? .yellow : .red)
        return VStack(spacing: 12) {
            Text("\(score)%").font(.system(size: 56, weight: .light)).monospacedDigit().foregroundStyle(color)
            ProgressView(value: Double(score), total: 100).tint(color).accessibilityLabel("사진 일치도")
            Text(LocalizedStringKey(holding ? "1.5초간 유지하세요…" : "기준 사진과 같은 구도로 맞춰주세요."))
                .font(.subheadline).foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity).padding(24)
        .background(.black.opacity(0.75), in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
    }

    private func startCamera() async {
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
        let result = await camera.start(reference: reference)
        guard !Task.isCancelled else { return }
        status = result
    }
}

private struct CameraRunCondition: Equatable {
    let active: Bool
    let reviewing: Bool
    let completed: Bool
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
    let events: AsyncStream<Event>
    private let continuation: AsyncStream<Event>.Continuation
    private var reference: VNFeaturePrintObservation?
    private var captureNextFrame = false
    private var tracking = PhotoMatchTracker()

    override init() {
        let stream = AsyncStream<Event>.makeStream(bufferingPolicy: .bufferingNewest(1))
        events = stream.stream
        continuation = stream.continuation
        super.init()
    }

    deinit { continuation.finish() }

    func start(reference: Data?) async -> Status {
        await withCheckedContinuation { result in
            queue.async { result.resume(returning: self.startSession(reference: reference)) }
        }
    }

    func takePhoto() { queue.async { self.captureNextFrame = true } }

    func stop() {
        queue.async {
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
                                                       options: [.lossyCompressionQuality: 0.82])
            continuation.yield(.capture(data))
        }
        guard let reference else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard tracking.shouldAnalyze(at: now) else { return }
        var distance: Float = 2.33
        if let live = try? featurePrint(using: VNImageRequestHandler(cvPixelBuffer: pixelBuffer)) {
            try? reference.computeDistance(&distance, to: live)
        }
        let result = tracking.update(distance: distance, at: now)
        continuation.yield(.match(result.score, result.holding, result.complete))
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
