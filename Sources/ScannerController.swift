import AVFoundation
import Foundation

// 摄像头扫码：AVFoundation 直接出条码内容，速度快、不挑角度
final class ScannerController: NSObject, ObservableObject, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()

    @Published var torchOn = false
    @Published var permissionDenied = false
    @Published var running = false

    var onCode: ((String) -> Void)?

    private let queue = DispatchQueue(label: "saojia.scanner")
    private var device: AVCaptureDevice?
    private var lastCode = ""
    private var lastTime = Date.distantPast

    private let types: [AVMetadataObject.ObjectType] = [
        .ean13, .ean8, .upce, .code128, .code39, .code93, .itf14,
        .qr, .pdf417, .dataMatrix
    ]

    // MARK: - 开关

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
                guard let self = self else { return }
                if ok {
                    self.configureAndRun()
                } else {
                    DispatchQueue.main.async { self.permissionDenied = true }
                }
            }
        default:
            permissionDenied = true
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async { self.running = false }
        }
        setTorch(false)
    }

    func toggleTorch() {
        setTorch(!torchOn)
    }

    private func setTorch(_ on: Bool) {
        guard let d = device, d.hasTorch else { return }
        queue.async {
            if (try? d.lockForConfiguration()) != nil {
                d.torchMode = on ? .on : .off
                d.unlockForConfiguration()
            }
            DispatchQueue.main.async { self.torchOn = on }
        }
    }

    // MARK: - 配置

    private func configureAndRun() {
        queue.async { [weak self] in
            guard let self = self else { return }
            if self.session.inputs.isEmpty {
                self.buildPipeline()
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async { self.running = self.session.isRunning }
        }
    }

    private func buildPipeline() {
        guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: d),
              session.canAddInput(input) else {
            return
        }
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720
        session.addInput(input)
        device = d

        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = types.filter { output.availableMetadataObjectTypes.contains($0) }
            if let conn = output.connection(with: .video), conn.isVideoOrientationSupported {
                conn.videoOrientation = .portrait
            }
        }

        // 近距离对焦，条码一般就在手机跟前
        if (try? d.lockForConfiguration()) != nil {
            if d.isFocusModeSupported(.continuousAutoFocus) {
                d.focusMode = .continuousAutoFocus
            }
            if d.isAutoFocusRangeRestrictionSupported {
                d.autoFocusRangeRestriction = .near
            }
            if d.isExposureModeSupported(.continuousAutoExposure) {
                d.exposureMode = .continuousAutoExposure
            }
            d.unlockForConfiguration()
        }

        session.commitConfiguration()
    }

    // MARK: - 回调

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = obj.stringValue,
              !value.isEmpty else { return }

        // 同一个码 1.2 秒内不重复算
        let now = Date()
        if value == lastCode && now.timeIntervalSince(lastTime) < 1.2 { return }
        lastCode = value
        lastTime = now

        Feedback.hit()
        onCode?(value)
    }
}
