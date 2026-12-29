import SwiftUI
import AVFoundation

// 摄像头画面铺满整屏
struct ScannerPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.backgroundColor = .black
        v.videoLayer.session = session
        v.videoLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.videoLayer.session !== session {
            uiView.videoLayer.session = session
        }
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var videoLayer: AVCaptureVideoPreviewLayer {
        // layerClass 已经指定成 AVCaptureVideoPreviewLayer
        return layer as! AVCaptureVideoPreviewLayer
    }
}
