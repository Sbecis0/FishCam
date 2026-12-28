import Foundation
import AVFoundation
import UIKit
import Combine

enum DashcamState: Equatable {
    case idle
    case armed        // Camera live, rolling pre-buffer active
    case recording    // Actively recording clip (pre-buffer preserved)
    case saving       // Stitching pre-buffer + main clip and saving to Photos
}

final class DashcamEngine: NSObject, ObservableObject {
    // MARK: - Published UI State
    @Published private(set) var state: DashcamState = .idle
    @Published private(set) var recordingElapsedSeconds: Int = 0
    @Published private(set) var savedClipsCount: Int = 0
    @Published private(set) var lastStatusMessage: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isUltraWideAvailable: Bool = true

    let captureSession = AVCaptureSession()

    /// Live microphone audio sample buffers forwarded to VoiceCommandService (zero mic contention).
    var onAudioSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called on main thread whenever a clip finishes saving to Photos.
    var onClipSaved: (() -> Void)?

    // MARK: - Queues
    private let sessionQueue = DispatchQueue(label: "com.fishcam.session", qos: .userInitiated)
    private let writerQueue = DispatchQueue(label: "com.fishcam.writer", qos: .userInitiated)

    // MARK: - Capture Outputs
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()

    // MARK: - Rolling Pre-Buffer & Writer State (accessed only on writerQueue)
    private let chunkDurationSeconds: Double = 2.0
    private var currentSettings: FishCamSettings
    private var activeWriter: AVAssetWriter?
    private var activeVideoInput: AVAssetWriterInput?
    private var activeAudioInput: AVAssetWriterInput?
    private var activeChunkURL: URL?
    private var activeChunkStartTime: CMTime?
    private var activeChunkHasSessionStarted: Bool = false

    private var completedPreBufferURLs: [URL] = []
    private var frozenPreBufferURLs: [URL] = []
    private var chunkSequenceCounter: Int = 0
    private var isRecordingActive: Bool = false
    private var isBufferingEnabled: Bool = true
    private var isSessionConfigured: Bool = false

    // MARK: - Timers
    private var elapsedTimer: Timer?
    private var recordingStartDate: Date?

    init(settings: FishCamSettings) {
        self.currentSettings = settings
        super.init()
        cleanupOrphanedTempFiles()
    }

    // MARK: - Public Lifecycle

    func start(with settings: FishCamSettings) {
        self.currentSettings = settings
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.configureAudioSession()
            if !self.isSessionConfigured {
                self.configureCaptureSession(with: settings)
            }
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
            self.writerQueue.async {
                self.isBufferingEnabled = settings.preBufferSeconds > 0
                self.isRecordingActive = false
            }
            DispatchQueue.main.async {
                self.state = .armed
                self.errorMessage = nil
            }
        }
    }

    func stop() {
        stopElapsedTimer()
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
            }
            self.writerQueue.async {
                self.abortActiveWriter()
                self.clearPreBufferFiles()
                self.isRecordingActive = false
            }
            DispatchQueue.main.async {
                self.state = .idle
            }
        }
    }

    func applySettings(_ settings: FishCamSettings) {
        let wasRecording = (state == .recording)
        self.currentSettings = settings

        // Don't reconfigure hardware mid-recording; changes will apply once stopped
        guard !wasRecording else { return }

        sessionQueue.async { [weak self] in
            guard let self, self.isSessionConfigured else { return }
            self.writerQueue.sync {
                self.abortActiveWriter()
                self.clearPreBufferFiles()
                self.isBufferingEnabled = settings.preBufferSeconds > 0
            }
            self.reconfigureCamera(with: settings)
        }
    }

    // MARK: - Recording Control ("Lo tengo" / "Parar")

    func startRecording() {
        guard state == .armed else { return }

        FeedbackService.playStartCue(enabled: currentSettings.soundAndHapticsEnabled)

        writerQueue.async { [weak self] in
            guard let self else { return }
            self.frozenPreBufferURLs = self.completedPreBufferURLs
            self.completedPreBufferURLs = []
            self.isRecordingActive = true

            // If pre-buffer was 0s, there is no active writer yet; next video frame will create one immediately.
        }

        DispatchQueue.main.async {
            self.state = .recording
            self.recordingStartDate = Date()
            self.recordingElapsedSeconds = 0
            self.errorMessage = nil
            self.startElapsedTimer()
        }
    }

    func stopRecording() {
        guard state == .recording else { return }

        stopElapsedTimer()
        FeedbackService.playStopCue(enabled: currentSettings.soundAndHapticsEnabled)

        DispatchQueue.main.async {
            self.state = .saving
        }

        let targetPreBuffer = Double(currentSettings.preBufferSeconds)
        let albumName = currentSettings.albumName

        writerQueue.async { [weak self] in
            guard let self else { return }
            self.isRecordingActive = false

            let preBufferSnapshot = self.frozenPreBufferURLs
            self.frozenPreBufferURLs = []

            let writerToFinish = self.activeWriter
            let vInput = self.activeVideoInput
            let aInput = self.activeAudioInput
            let mainURL = self.activeChunkURL

            // Reset active writer references immediately so pre-buffering can resume cleanly
            self.activeWriter = nil
            self.activeVideoInput = nil
            self.activeAudioInput = nil
            self.activeChunkURL = nil
            self.activeChunkStartTime = nil
            self.activeChunkHasSessionStarted = false

            guard let writerToFinish, let mainURL else {
                self.deleteFiles(preBufferSnapshot)
                DispatchQueue.main.async {
                    self.state = .armed
                    self.showStatus("Grabación demasiado corta")
                }
                return
            }

            vInput?.markAsFinished()
            aInput?.markAsFinished()

            writerToFinish.finishWriting { [weak self] in
                guard let self else { return }
                Task {
                    await self.finalizeAndSave(
                        preBufferURLs: preBufferSnapshot,
                        mainURL: mainURL,
                        targetPreBuffer: targetPreBuffer,
                        albumName: albumName
                    )
                }
            }
        }
    }

    func toggleRecording() {
        switch state {
        case .armed:
            startRecording()
        case .recording:
            stopRecording()
        case .idle, .saving:
            break
        }
    }

    // MARK: - Finalize & Save

    private func finalizeAndSave(
        preBufferURLs: [URL],
        mainURL: URL,
        targetPreBuffer: Double,
        albumName: String
    ) async {
        var stitchedURL: URL?
        do {
            let finalURL = try await VideoStitcher.stitch(
                preBufferURLs: preBufferURLs,
                mainRecordingURL: mainURL,
                targetPreBufferSeconds: targetPreBuffer
            )
            stitchedURL = finalURL

            try await PhotoLibraryService.saveVideo(at: finalURL, toAlbum: albumName)

            await MainActor.run {
                self.savedClipsCount += 1
                self.state = .armed
                self.onClipSaved?()
                self.showStatus("Clip guardado en \(albumName)")
            }
        } catch {
            await MainActor.run {
                self.state = .armed
                self.errorMessage = error.localizedDescription
            }
        }

        // Clean up temporary files
        var filesToDelete = preBufferURLs
        filesToDelete.append(mainURL)
        if let stitchedURL, stitchedURL != mainURL {
            filesToDelete.append(stitchedURL)
        }
        deleteFiles(filesToDelete)
    }

    // MARK: - Audio & Capture Session Setup

    private func configureAudioSession() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers]
            )
            try audioSession.setActive(true)
        } catch {
            DispatchQueue.main.async {
                self.errorMessage = "Error de audio: \(error.localizedDescription)"
            }
        }
    }

    private func configureCaptureSession(with settings: FishCamSettings) {
        captureSession.automaticallyConfiguresApplicationAudioSession = false
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.sessionPreset = settings.quality.sessionPreset

        // Check ultra-wide availability (iPhone 15 has it)
        let ultraWideAvailable = AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back) != nil
        DispatchQueue.main.async {
            self.isUltraWideAvailable = ultraWideAvailable
        }

        // Video device
        guard let camera = selectCamera(for: settings.lens),
              let vInput = try? AVCaptureDeviceInput(device: camera),
              captureSession.canAddInput(vInput) else {
            DispatchQueue.main.async {
                self.errorMessage = "No se pudo abrir la cámara trasera."
            }
            return
        }
        captureSession.addInput(vInput)
        self.videoInput = vInput
        configureFrameRate(for: camera, fps: settings.quality.frameRate)

        // Audio device
        if let mic = AVCaptureDevice.default(for: .audio),
           let aInput = try? AVCaptureDeviceInput(device: mic),
           captureSession.canAddInput(aInput) {
            captureSession.addInput(aInput)
            self.audioInput = aInput
        }

        // Video output
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ]
        videoOutput.setSampleBufferDelegate(self, queue: writerQueue)
        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }

        configureStabilization(enabled: settings.stabilizationEnabled)

        // Audio output
        audioOutput.setSampleBufferDelegate(self, queue: writerQueue)
        if captureSession.canAddOutput(audioOutput) {
            captureSession.addOutput(audioOutput)
        }

        isSessionConfigured = true
    }

    private func reconfigureCamera(with settings: FishCamSettings) {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.sessionPreset = settings.quality.sessionPreset

        if let currentVideoInput = videoInput {
            captureSession.removeInput(currentVideoInput)
        }

        if let camera = selectCamera(for: settings.lens),
           let newVideoInput = try? AVCaptureDeviceInput(device: camera),
           captureSession.canAddInput(newVideoInput) {
            captureSession.addInput(newVideoInput)
            self.videoInput = newVideoInput
            configureFrameRate(for: camera, fps: settings.quality.frameRate)
        }

        configureStabilization(enabled: settings.stabilizationEnabled)
    }

    private func selectCamera(for lens: LensOption) -> AVCaptureDevice? {
        if let preferred = AVCaptureDevice.default(lens.deviceType, for: .video, position: .back) {
            return preferred
        }
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    }

    private func configureFrameRate(for device: AVCaptureDevice, fps: Int32) {
        do {
            try device.lockForConfiguration()
            let targetDuration = CMTime(value: 1, timescale: fps)
            let supported = device.activeFormat.videoSupportedFrameRateRanges.contains {
                Double(fps) >= $0.minFrameRate && Double(fps) <= $0.maxFrameRate
            }
            if supported {
                device.activeVideoMinFrameDuration = targetDuration
                device.activeVideoMaxFrameDuration = targetDuration
            }
            device.unlockForConfiguration()
        } catch {
            // Keep default format frame rate if lock fails
        }
    }

    private func configureStabilization(enabled: Bool) {
        guard let connection = videoOutput.connection(with: .video),
              connection.isVideoStabilizationSupported else { return }
        connection.preferredVideoStabilizationMode = enabled ? .cinematic : .off
    }

    // MARK: - Rolling AVAssetWriter Management (writerQueue only)

    private func createNewWriter(startPTS: CMTime) {
        chunkSequenceCounter += 1
        let seq = String(format: "%08d", chunkSequenceCounter)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("fc_chunk_\(seq)_\(UUID().uuidString.prefix(6)).mov")

        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else { return }

        let quality = currentSettings.quality
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: quality.width,
            AVVideoHeightKey: quality.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: quality.averageBitRate,
                AVVideoExpectedSourceFrameRateKey: quality.frameRate,
                AVVideoMaxKeyFrameIntervalKey: quality.frameRate,
                AVVideoAllowFrameReorderingKey: false,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]

        let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        vInput.expectsMediaDataInRealTime = true
        vInput.transform = preferredVideoTransform()

        let audioSettings: [String: Any] = audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mov) ?? [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48000,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 96000
        ]

        let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        aInput.expectsMediaDataInRealTime = true

        if writer.canAdd(vInput) { writer.add(vInput) }
        if writer.canAdd(aInput) { writer.add(aInput) }

        guard writer.startWriting() else { return }
        writer.startSession(atSourceTime: startPTS)

        self.activeWriter = writer
        self.activeVideoInput = vInput
        self.activeAudioInput = aInput
        self.activeChunkURL = url
        self.activeChunkStartTime = startPTS
        self.activeChunkHasSessionStarted = true
    }

    private func rotatePreBufferChunk(nextPTS: CMTime) {
        guard let finishingWriter = activeWriter,
              let finishedURL = activeChunkURL else {
            createNewWriter(startPTS: nextPTS)
            return
        }

        let vInput = activeVideoInput
        let aInput = activeAudioInput

        // Immediately start next chunk so zero frames are dropped
        activeWriter = nil
        activeVideoInput = nil
        activeAudioInput = nil
        activeChunkURL = nil
        activeChunkStartTime = nil
        activeChunkHasSessionStarted = false

        createNewWriter(startPTS: nextPTS)

        // Finish previous chunk asynchronously and keep strict chronological order
        vInput?.markAsFinished()
        aInput?.markAsFinished()
        let maxChunks = max(1, Int(ceil(Double(currentSettings.preBufferSeconds) / chunkDurationSeconds)))

        finishingWriter.finishWriting { [weak self] in
            guard let self else { return }
            self.writerQueue.async {
                if finishingWriter.status == .completed {
                    if self.isRecordingActive {
                        self.frozenPreBufferURLs.append(finishedURL)
                        self.frozenPreBufferURLs.sort { $0.lastPathComponent < $1.lastPathComponent }
                    } else {
                        self.completedPreBufferURLs.append(finishedURL)
                        self.completedPreBufferURLs.sort { $0.lastPathComponent < $1.lastPathComponent }
                        while self.completedPreBufferURLs.count > maxChunks {
                            let evicted = self.completedPreBufferURLs.removeFirst()
                            try? FileManager.default.removeItem(at: evicted)
                        }
                    }
                } else {
                    try? FileManager.default.removeItem(at: finishedURL)
                }
            }
        }
    }

    private func abortActiveWriter() {
        activeWriter?.cancelWriting()
        if let url = activeChunkURL {
            try? FileManager.default.removeItem(at: url)
        }
        activeWriter = nil
        activeVideoInput = nil
        activeAudioInput = nil
        activeChunkURL = nil
        activeChunkStartTime = nil
        activeChunkHasSessionStarted = false
    }

    private func clearPreBufferFiles() {
        deleteFiles(completedPreBufferURLs)
        completedPreBufferURLs = []
        deleteFiles(frozenPreBufferURLs)
        frozenPreBufferURLs = []
    }

    private func deleteFiles(_ urls: [URL]) {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func cleanupOrphanedTempFiles() {
        let tmp = FileManager.default.temporaryDirectory
        guard let items = try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil) else { return }
        for item in items where item.lastPathComponent.hasPrefix("fc_chunk_") || item.lastPathComponent.hasPrefix("FishCam_") {
            try? FileManager.default.removeItem(at: item)
        }
    }

    private func preferredVideoTransform() -> CGAffineTransform {
        switch currentSettings.orientation {
        case .landscape:
            return .identity
        case .portrait:
            return CGAffineTransform(rotationAngle: .pi / 2)
        case .auto:
            let deviceOrientation = UIDevice.current.orientation
            switch deviceOrientation {
            case .landscapeLeft:
                return .identity
            case .landscapeRight:
                return CGAffineTransform(rotationAngle: .pi)
            case .portraitUpsideDown:
                return CGAffineTransform(rotationAngle: -.pi / 2)
            default:
                return CGAffineTransform(rotationAngle: .pi / 2)
            }
        }
    }

    // MARK: - Elapsed & Auto-Stop Timer

    private func startElapsedTimer() {
        stopElapsedTimer()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, let start = self.recordingStartDate else { return }
            let elapsed = Int(Date().timeIntervalSince(start))
            self.recordingElapsedSeconds = elapsed

            let limit = self.currentSettings.maxClipSeconds
            if limit > 0 && elapsed >= limit {
                self.showStatus("Límite de \(limit / 60) min alcanzado · Guardando")
                self.stopRecording()
            }
        }
    }

    private func stopElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    private func showStatus(_ message: String) {
        DispatchQueue.main.async {
            self.lastStatusMessage = message
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
                if self?.lastStatusMessage == message {
                    self?.lastStatusMessage = nil
                }
            }
        }
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate & AudioDelegate

extension DashcamEngine: AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output === audioOutput {
            // Forward live audio to offline voice recognition (single mic stream, zero conflicts)
            onAudioSampleBuffer?(sampleBuffer)

            guard isRecordingActive || isBufferingEnabled,
                  let writer = activeWriter,
                  writer.status == .writing,
                  activeChunkHasSessionStarted,
                  let startPTS = activeChunkStartTime,
                  let aInput = activeAudioInput,
                  aInput.isReadyForMoreMediaData else { return }

            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            if pts >= startPTS {
                aInput.append(sampleBuffer)
            }
            return
        }

        // Video frame
        guard output === videoOutput,
              isRecordingActive || isBufferingEnabled else { return }

        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        if activeWriter == nil {
            createNewWriter(startPTS: pts)
        } else if !isRecordingActive,
                  let startPTS = activeChunkStartTime,
                  CMTimeSubtract(pts, startPTS).seconds >= chunkDurationSeconds {
            rotatePreBufferChunk(nextPTS: pts)
        }

        if let writer = activeWriter,
           writer.status == .writing,
           let vInput = activeVideoInput,
           vInput.isReadyForMoreMediaData {
            vInput.append(sampleBuffer)
        }
    }
}
