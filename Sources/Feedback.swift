import AudioToolbox
import UIKit

// 扫码「滴」一声 + 手上震一下
enum Feedback {
    static func hit() {
        AudioServicesPlaySystemSound(1104)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func ok() {
        AudioServicesPlaySystemSound(1114)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warn() {
        AudioServicesPlaySystemSound(1107)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
