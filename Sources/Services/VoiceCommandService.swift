import Foundation
import Speech
import AVFoundation
import Combine

enum VoiceCommand {
    case startRecording
    case stopRecording
}

final class VoiceCommandService: ObservableObject {
    @Published private(set) var isListening: Bool = false
    @Published private(set) var isOfflineSupported: Bool = false
    @Published private(set) var lastHeardSnippet: String = ""
    @Published private(set) var statusNote: String?

    var onCommand: ((VoiceCommand) -> Void)?

    /// Provided by the coordinator so we only match start commands while armed and stop commands while recording.
    var isCurrentlyRecordingProvider: (() -> Bool)?

    private let speechRecognizer: SFSpeechRecognizer?
    private let recognitionQueue = DispatchQueue(label: "com.fishcam.speech", qos: .userInitiated)

    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var activeCycleID: UUID?
    private var cycleTimer: Timer?
    private var isEnabled: Bool = false

    private var startPhrase: String = "lo tengo"
    private var stopPhrase: String = "parar"
    private var offlineOnly: Bool = true
    private var lastTriggerDate: Date = .distantPast
    private let triggerCooldown: TimeInterval = 2.0

    init() {
        self.speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
            ?? SFSpeechRecognizer(locale: Locale.current)
        self.isOfflineSupported = speechRecognizer?.supportsOnDeviceRecognition ?? false
    }

    func requestAuthorization() async -> Bool {
        let current = SFSpeechRecognizer.authorizationStatus()
        switch current {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
        default:
            return false
        }
    }

    func configure(settings: FishCamSettings) {
        recognitionQueue.async { [weak self] in
            guard let self else { return }
            self.startPhrase = Self.normalize(settings.startPhrase.isEmpty ? "lo tengo" : settings.startPhrase)
            self.stopPhrase = Self.normalize(settings.stopPhrase.isEmpty ? "parar" : settings.stopPhrase)
            self.offlineOnly = settings.offlineOnlySpeech
        }
    }

    func startListening(with settings: FishCamSettings) {
        configure(settings: settings)

        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            DispatchQueue.main.async {
                self.isListening = false
                self.statusNote = "Permiso de reconocimiento de voz no concedido."
            }
            return
        }

        recognitionQueue.async { [weak self] in
            guard let self else { return }
            self.isEnabled = true
            self.beginNewRecognitionCycle()
        }
    }

    func stopListening() {
        recognitionQueue.async { [weak self] in
            guard let self else { return }
            self.isEnabled = false
            self.tearDownCurrentCycle()
            DispatchQueue.main.async {
                self.isListening = false
                self.lastHeardSnippet = ""
                self.cycleTimer?.invalidate()
                self.cycleTimer = nil
            }
        }
    }

    /// Feeds live microphone buffers directly from DashcamEngine (no AVAudioEngine needed).
    func append(sampleBuffer: CMSampleBuffer) {
        recognitionQueue.async { [weak self] in
            guard let self, self.isEnabled else { return }
            self.recognitionRequest?.appendAudioSampleBuffer(sampleBuffer)
        }
    }

    // MARK: - Internal Cycle Management (recognitionQueue)

    private func beginNewRecognitionCycle() {
        tearDownCurrentCycle()

        guard isEnabled, let recognizer = speechRecognizer, recognizer.isAvailable else {
            DispatchQueue.main.async {
                self.isListening = false
                self.statusNote = "Reconocimiento de voz no disponible."
            }
            return
        }

        let cycleID = UUID()
        self.activeCycleID = cycleID

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.contextualStrings = [
            startPhrase,
            stopPhrase,
            "lo tengo",
            "la tengo",
            "picada",
            "grabar",
            "parar",
            "para",
            "cortar",
            "detener",
            "stop"
        ]

        let supportsOffline = recognizer.supportsOnDeviceRecognition
        request.requiresOnDeviceRecognition = (offlineOnly && supportsOffline)

        self.recognitionRequest = request

        DispatchQueue.main.async {
            self.isOfflineSupported = supportsOffline
            self.isListening = true
            if self.offlineOnly && !supportsOffline {
                self.statusNote = "Activa Dictado en español en Ajustes > General > Teclado para uso sin cobertura."
            } else {
                self.statusNote = nil
            }
            self.scheduleCycleRestart(for: cycleID)
        }

        self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            self.recognitionQueue.async {
                // CRITICAL: Ignore callbacks from previously canceled/superseded recognition cycles!
                guard self.isEnabled, self.activeCycleID == cycleID else { return }

                if let result {
                    let rawText = result.bestTranscription.formattedString
                    let normalized = Self.normalize(rawText)

                    let tail = rawText.split(separator: " ").suffix(4).joined(separator: " ")
                    DispatchQueue.main.async {
                        self.lastHeardSnippet = tail
                    }

                    if self.evaluateTranscript(normalized) {
                        // Recycle cleanly to clear the matched command from the transcript
                        self.beginNewRecognitionCycle()
                        return
                    }

                    if result.isFinal {
                        self.beginNewRecognitionCycle()
                        return
                    }
                }

                if error != nil {
                    // Only restart if this cycle is STILL the active cycle (not canceled by us)
                    self.recognitionQueue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                        guard let self, self.isEnabled, self.activeCycleID == cycleID else { return }
                        self.beginNewRecognitionCycle()
                    }
                }
            }
        }
    }

    private func tearDownCurrentCycle() {
        // Invalidate cycleID FIRST so the canceled task's async error callback is ignored
        activeCycleID = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }

    private func scheduleCycleRestart(for cycleID: UUID) {
        cycleTimer?.invalidate()
        // Restart proactively at 50s to stay under Apple's 60s continuous recognition cap
        cycleTimer = Timer.scheduledTimer(withTimeInterval: 50.0, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.recognitionQueue.async {
                guard self.isEnabled, self.activeCycleID == cycleID else { return }
                self.beginNewRecognitionCycle()
            }
        }
    }

    // MARK: - Command Matching

    private func evaluateTranscript(_ normalizedText: String) -> Bool {
        guard Date().timeIntervalSince(lastTriggerDate) >= triggerCooldown else {
            return false
        }

        let recentWords = normalizedText.split(separator: " ").suffix(6).joined(separator: " ")
        let isRecording = isCurrentlyRecordingProvider?() ?? false

        if !isRecording {
            var startCandidates = [startPhrase]
            if startPhrase == "lo tengo" {
                startCandidates.append(contentsOf: ["la tengo", "tengo uno", "picada", "grabar", "graba"])
            }
            for phrase in startCandidates where !phrase.isEmpty && recentWords.contains(phrase) {
                lastTriggerDate = Date()
                DispatchQueue.main.async {
                    self.onCommand?(.startRecording)
                }
                return true
            }
        } else {
            var stopCandidates = [stopPhrase]
            if stopPhrase == "parar" {
                stopCandidates.append(contentsOf: ["para", "detener", "cortar", "corta", "stop"])
            }
            for phrase in stopCandidates where !phrase.isEmpty && recentWords.contains(phrase) {
                lastTriggerDate = Date()
                DispatchQueue.main.async {
                    self.onCommand?(.stopRecording)
                }
                return true
            }
        }

        return false
    }

    private static func normalize(_ input: String) -> String {
        input
            .lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "es_ES"))
            .replacingOccurrences(of: "[^a-z0-9\\s]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
