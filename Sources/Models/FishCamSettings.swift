import Foundation
import AVFoundation
import SwiftUI
import Combine

enum AppTheme: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "Automático"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum LensOption: String, CaseIterable, Identifiable {
    case ultraWide = "0.5x"
    case wide = "1x"

    var id: String { rawValue }

    var displayLabel: String {
        switch self {
        case .ultraWide: return "0,5x"
        case .wide: return "1x"
        }
    }

    var deviceType: AVCaptureDevice.DeviceType {
        switch self {
        case .ultraWide: return .builtInUltraWideCamera
        case .wide: return .builtInWideAngleCamera
        }
    }
}

enum VideoQuality: String, CaseIterable, Identifiable {
    case hd1080p30 = "1080p30"
    case hd1080p60 = "1080p60"
    case hd720p30 = "720p30"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hd1080p30: return "1080p · 30 fps (Recomendado)"
        case .hd1080p60: return "1080p · 60 fps (Más fluido)"
        case .hd720p30: return "720p · 30 fps (Máx. batería)"
        }
    }

    var shortLabel: String {
        switch self {
        case .hd1080p30: return "1080p 30"
        case .hd1080p60: return "1080p 60"
        case .hd720p30: return "720p 30"
        }
    }

    var sessionPreset: AVCaptureSession.Preset {
        switch self {
        case .hd1080p30, .hd1080p60: return .hd1920x1080
        case .hd720p30: return .hd1280x720
        }
    }

    var width: Int {
        switch self {
        case .hd1080p30, .hd1080p60: return 1920
        case .hd720p30: return 1280
        }
    }

    var height: Int {
        switch self {
        case .hd1080p30, .hd1080p60: return 1080
        case .hd720p30: return 720
        }
    }

    var frameRate: Int32 {
        switch self {
        case .hd1080p30, .hd720p30: return 30
        case .hd1080p60: return 60
        }
    }

    var averageBitRate: Int {
        switch self {
        case .hd1080p30: return 8_000_000
        case .hd1080p60: return 12_000_000
        case .hd720p30: return 4_500_000
        }
    }
}

enum RecordingOrientation: String, CaseIterable, Identifiable {
    case auto = "auto"
    case landscape = "landscape"
    case portrait = "portrait"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .auto: return "Automática"
        case .landscape: return "Horizontal (YouTube / Acción)"
        case .portrait: return "Vertical (Reels / TikTok)"
        }
    }
}

final class FishCamSettings: ObservableObject {
    static let preBufferOptions: [Int] = [0, 5, 10, 15]
    static let maxClipOptions: [Int] = [120, 300, 600, 0]

    @Published var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }
    @Published var anglerName: String {
        didSet { defaults.set(anglerName, forKey: Keys.anglerName) }
    }
    @Published var friendCode: String {
        didSet { defaults.set(friendCode, forKey: Keys.friendCode) }
    }
    @Published var geminiApiKey: String {
        didSet { defaults.set(geminiApiKey, forKey: Keys.geminiApiKey) }
    }
    @Published var lens: LensOption {
        didSet { defaults.set(lens.rawValue, forKey: Keys.lens) }
    }
    @Published var quality: VideoQuality {
        didSet { defaults.set(quality.rawValue, forKey: Keys.quality) }
    }
    @Published var preBufferSeconds: Int {
        didSet { defaults.set(preBufferSeconds, forKey: Keys.preBufferSeconds) }
    }
    @Published var maxClipSeconds: Int {
        didSet { defaults.set(maxClipSeconds, forKey: Keys.maxClipSeconds) }
    }
    @Published var orientation: RecordingOrientation {
        didSet { defaults.set(orientation.rawValue, forKey: Keys.orientation) }
    }
    @Published var voiceEnabled: Bool {
        didSet { defaults.set(voiceEnabled, forKey: Keys.voiceEnabled) }
    }
    @Published var offlineOnlySpeech: Bool {
        didSet { defaults.set(offlineOnlySpeech, forKey: Keys.offlineOnlySpeech) }
    }
    @Published var startPhrase: String {
        didSet { defaults.set(startPhrase, forKey: Keys.startPhrase) }
    }
    @Published var stopPhrase: String {
        didSet { defaults.set(stopPhrase, forKey: Keys.stopPhrase) }
    }
    @Published var soundAndHapticsEnabled: Bool {
        didSet { defaults.set(soundAndHapticsEnabled, forKey: Keys.soundAndHapticsEnabled) }
    }
    @Published var volumeTriggerEnabled: Bool {
        didSet { defaults.set(volumeTriggerEnabled, forKey: Keys.volumeTriggerEnabled) }
    }
    @Published var stabilizationEnabled: Bool {
        didSet { defaults.set(stabilizationEnabled, forKey: Keys.stabilizationEnabled) }
    }
    @Published var albumName: String {
        didSet { defaults.set(albumName, forKey: Keys.albumName) }
    }

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let theme = "fishcam.theme"
        static let anglerName = "fishcam.anglerName"
        static let friendCode = "fishcam.friendCode"
        static let geminiApiKey = "fishcam.geminiApiKey"
        static let lens = "fishcam.lens"
        static let quality = "fishcam.quality"
        static let preBufferSeconds = "fishcam.preBufferSeconds"
        static let maxClipSeconds = "fishcam.maxClipSeconds"
        static let orientation = "fishcam.orientation"
        static let voiceEnabled = "fishcam.voiceEnabled"
        static let offlineOnlySpeech = "fishcam.offlineOnlySpeech"
        static let startPhrase = "fishcam.startPhrase"
        static let stopPhrase = "fishcam.stopPhrase"
        static let soundAndHapticsEnabled = "fishcam.soundAndHapticsEnabled"
        static let volumeTriggerEnabled = "fishcam.volumeTriggerEnabled"
        static let stabilizationEnabled = "fishcam.stabilizationEnabled"
        static let albumName = "fishcam.albumName"
    }

    init() {
        let d = UserDefaults.standard
        self.theme = AppTheme(rawValue: d.string(forKey: Keys.theme) ?? "") ?? .system
        self.anglerName = d.string(forKey: Keys.anglerName) ?? "Pescador"

        if let savedCode = d.string(forKey: Keys.friendCode), !savedCode.isEmpty {
            self.friendCode = savedCode
        } else {
            let randomNum = Int.random(in: 1000...9999)
            let generated = "#FC-\(randomNum)"
            d.set(generated, forKey: Keys.friendCode)
            self.friendCode = generated
        }

        self.geminiApiKey = d.string(forKey: Keys.geminiApiKey) ?? ""
        self.lens = LensOption(rawValue: d.string(forKey: Keys.lens) ?? "") ?? .ultraWide
        self.quality = VideoQuality(rawValue: d.string(forKey: Keys.quality) ?? "") ?? .hd1080p30
        self.preBufferSeconds = d.object(forKey: Keys.preBufferSeconds) as? Int ?? 10
        self.maxClipSeconds = d.object(forKey: Keys.maxClipSeconds) as? Int ?? 300
        self.orientation = RecordingOrientation(rawValue: d.string(forKey: Keys.orientation) ?? "") ?? .auto
        self.voiceEnabled = d.object(forKey: Keys.voiceEnabled) as? Bool ?? true
        self.offlineOnlySpeech = d.object(forKey: Keys.offlineOnlySpeech) as? Bool ?? true
        self.startPhrase = d.string(forKey: Keys.startPhrase) ?? "lo tengo"
        self.stopPhrase = d.string(forKey: Keys.stopPhrase) ?? "parar"
        self.soundAndHapticsEnabled = d.object(forKey: Keys.soundAndHapticsEnabled) as? Bool ?? true
        self.volumeTriggerEnabled = d.object(forKey: Keys.volumeTriggerEnabled) as? Bool ?? true
        self.stabilizationEnabled = d.object(forKey: Keys.stabilizationEnabled) as? Bool ?? true
        self.albumName = d.string(forKey: Keys.albumName) ?? "FishCam"
    }

    func cyclePreBuffer() {
        guard let idx = Self.preBufferOptions.firstIndex(of: preBufferSeconds) else {
            preBufferSeconds = 10
            return
        }
        preBufferSeconds = Self.preBufferOptions[(idx + 1) % Self.preBufferOptions.count]
    }

    func toggleLens() {
        lens = (lens == .ultraWide) ? .wide : .ultraWide
    }

    func cycleTheme() {
        switch theme {
        case .system: theme = .light
        case .light: theme = .dark
        case .dark: theme = .system
        }
    }

    static func maxClipLabel(for seconds: Int) -> String {
        if seconds <= 0 { return "Sin límite" }
        return "\(seconds / 60) min"
    }
}
