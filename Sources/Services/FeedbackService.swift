import Foundation
import AudioToolbox
import UIKit

enum FeedbackService {
    /// Crisp iOS camera begin-recording sound + strong haptic confirmation.
    static func playStartCue(enabled: Bool) {
        guard enabled else { return }
        DispatchQueue.main.async {
            AudioServicesPlaySystemSound(1113) // Begin video recording tone
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.success)
        }
    }

    /// Crisp iOS camera end-recording sound + double haptic tap.
    static func playStopCue(enabled: Bool) {
        guard enabled else { return }
        DispatchQueue.main.async {
            AudioServicesPlaySystemSound(1114) // End video recording tone
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.warning)
        }
    }

    static func lightTap() {
        DispatchQueue.main.async {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
        }
    }
}
