import Foundation
import AVFoundation
import MediaPlayer

/// Listens for physical volume button presses (and standard Bluetooth camera shutter remotes)
/// as a wind-proof backup trigger for starting and stopping recording.
final class VolumeTriggerService: NSObject {
    var onTrigger: (() -> Void)?

    private var observation: NSKeyValueObservation?
    private var isEnabled: Bool = false
    private var lastTriggerDate: Date = .distantPast
    private var lastKnownVolume: Float = -1

    func start(enabled: Bool) {
        self.isEnabled = enabled
        guard observation == nil else { return }

        let session = AVAudioSession.sharedInstance()
        lastKnownVolume = session.outputVolume

        observation = session.observe(\.outputVolume, options: [.new, .old]) { [weak self] _, change in
            guard let self, self.isEnabled else { return }
            guard let newVal = change.newValue, newVal != self.lastKnownVolume else { return }
            self.lastKnownVolume = newVal

            let now = Date()
            guard now.timeIntervalSince(self.lastTriggerDate) > 0.8 else { return }
            self.lastTriggerDate = now

            DispatchQueue.main.async {
                self.onTrigger?()
            }
        }
    }

    func setEnabled(_ enabled: Bool) {
        self.isEnabled = enabled
    }

    func stop() {
        observation?.invalidate()
        observation = nil
    }

    deinit {
        stop()
    }
}
