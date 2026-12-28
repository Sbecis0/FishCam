import SwiftUI
import AVFoundation
import UIKit

struct DashcamView: View {
    @ObservedObject var settings: FishCamSettings
    let onClipSaved: () -> Void
    let onClose: () -> Void

    @StateObject private var engine: DashcamEngine
    @StateObject private var voiceService = VoiceCommandService()

    @State private var volumeTrigger = VolumeTriggerService()
    @State private var permissionsGranted: Bool = false
    @State private var permissionsChecked: Bool = false
    @State private var isBlackoutMode: Bool = false
    @State private var showSettings: Bool = false
    @State private var batteryPercent: Int = 100
    @State private var isThermalHot: Bool = false

    @Environment(\.scenePhase) private var scenePhase

    init(settings: FishCamSettings, onClipSaved: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.settings = settings
        self.onClipSaved = onClipSaved
        self.onClose = onClose
        _engine = StateObject(wrappedValue: DashcamEngine(settings: settings))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if !permissionsChecked {
                ProgressView("Preparando Dashcam...")
                    .tint(.teal)
            } else if !permissionsGranted {
                permissionsRequiredView
            } else {
                if !isBlackoutMode {
                    CameraPreviewView(session: engine.captureSession)
                        .ignoresSafeArea()

                    cameraHUD
                }

                if isBlackoutMode {
                    BlackoutOverlayView(
                        state: engine.state,
                        elapsedSeconds: engine.recordingElapsedSeconds,
                        startPhrase: settings.startPhrase,
                        stopPhrase: settings.stopPhrase,
                        voiceEnabled: settings.voiceEnabled,
                        onUnlock: { isBlackoutMode = false }
                    )
                    .transition(.opacity)
                }
            }
        }
        .statusBarHidden(true)
        .sheet(isPresented: $showSettings) {
            SettingsView(
                settings: settings,
                isOfflineSpeechSupported: voiceService.isOfflineSupported,
                isUltraWideAvailable: engine.isUltraWideAvailable,
                onApplyChanges: applyAllSettings
            )
        }
        .task {
            await requestAllPermissionsAndStart()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            voiceService.stopListening()
            volumeTrigger.stop()
            engine.stop()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                UIApplication.shared.isIdleTimerDisabled = true
                refreshDeviceStatus()
                if permissionsGranted && engine.state == .idle {
                    startServices()
                }
            case .background:
                UIApplication.shared.isIdleTimerDisabled = false
                if engine.state == .recording {
                    engine.stopRecording()
                }
                voiceService.stopListening()
                volumeTrigger.stop()
            default:
                break
            }
        }
    }

    // MARK: - Outdoor HUD

    private var cameraHUD: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    if engine.state == .recording {
                        engine.stopRecording()
                    }
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
                .foregroundColor(.white)
                .disabled(engine.state == .saving)

                statusBadge

                Spacer()

                if isThermalHot {
                    Label("Calor", systemImage: "thermometer.high")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.85))
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                }

                Label("\(batteryPercent)%", systemImage: batteryIconName)
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
                .foregroundColor(.white)
                .disabled(engine.state == .recording || engine.state == .saving)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            VStack(spacing: 6) {
                if let error = engine.errorMessage {
                    toastPill(text: error, color: .red.opacity(0.9))
                } else if let status = engine.lastStatusMessage {
                    toastPill(text: status, color: .teal.opacity(0.92))
                } else if let note = voiceService.statusNote, settings.voiceEnabled {
                    toastPill(text: note, color: .orange.opacity(0.88))
                }

                if settings.voiceEnabled && voiceService.isListening && !voiceService.lastHeardSnippet.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform")
                            .foregroundColor(.teal)
                        Text("«\(voiceService.lastHeardSnippet)»")
                            .lineLimit(1)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.55))
                    .clipShape(Capsule())
                }
            }
            .padding(.top, 10)
            .padding(.horizontal, 16)

            Spacer()

            HStack(spacing: 10) {
                if engine.isUltraWideAvailable {
                    quickPillButton(
                        title: settings.lens.displayLabel,
                        icon: "camera.aperture",
                        highlighted: settings.lens == .ultraWide
                    ) {
                        FeedbackService.lightTap()
                        settings.toggleLens()
                        engine.applySettings(settings)
                    }
                    .disabled(engine.state == .recording || engine.state == .saving)
                }

                quickPillButton(
                    title: settings.preBufferSeconds == 0 ? "Pre: OFF" : "Pre: \(settings.preBufferSeconds)s",
                    icon: "clock.arrow.circlepath",
                    highlighted: settings.preBufferSeconds > 0
                ) {
                    FeedbackService.lightTap()
                    settings.cyclePreBuffer()
                    engine.applySettings(settings)
                }
                .disabled(engine.state == .recording || engine.state == .saving)

                quickPillButton(
                    title: settings.voiceEnabled ? "Voz ON" : "Voz OFF",
                    icon: settings.voiceEnabled ? "mic.fill" : "mic.slash.fill",
                    highlighted: settings.voiceEnabled
                ) {
                    FeedbackService.lightTap()
                    settings.voiceEnabled.toggle()
                    if settings.voiceEnabled {
                        voiceService.startListening(with: settings)
                    } else {
                        voiceService.stopListening()
                    }
                }

                Text(settings.quality.shortLabel)
                    .font(.caption.bold())
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 18)

            HStack {
                Button {
                    FeedbackService.lightTap()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isBlackoutMode = true
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 20, weight: .semibold))
                        Text("Modo Arnés")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(width: 82, height: 60)
                    .background(Color.black.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Spacer()

                Button {
                    engine.toggleRecording()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(Color.white, lineWidth: 4)
                            .frame(width: 78, height: 78)

                        if engine.state == .saving {
                            ProgressView()
                                .tint(.white)
                        } else if engine.state == .recording {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.red)
                                .frame(width: 32, height: 32)
                        } else {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 64, height: 64)
                        }
                    }
                }
                .disabled(engine.state == .saving)

                Spacer()

                Button {
                    if let url = URL(string: "photos-redirect://") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 20, weight: .semibold))
                        Text("Fotos")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(width: 82, height: 60)
                    .background(Color.black.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 28)
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusDotColor)
                .frame(width: 8, height: 8)

            Text(statusBadgeText)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(engine.state == .recording ? Color.red.opacity(0.85) : Color.black.opacity(0.65))
        .clipShape(Capsule())
    }

    private var statusDotColor: Color {
        switch engine.state {
        case .armed: return .green
        case .recording: return .white
        case .saving: return .blue
        case .idle: return .gray
        }
    }

    private var statusBadgeText: String {
        switch engine.state {
        case .armed:
            return settings.voiceEnabled ? "«\(settings.startPhrase.uppercased())»" : "LISTA"
        case .recording:
            return "REC \(formatElapsed(engine.recordingElapsedSeconds))"
        case .saving:
            return "GUARDANDO"
        case .idle:
            return "INICIANDO"
        }
    }

    private func quickPillButton(title: String, icon: String, highlighted: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(size: 13, weight: .bold))
            }
            .foregroundColor(highlighted ? .black : .white)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(highlighted ? Color.teal : Color.black.opacity(0.6))
            .clipShape(Capsule())
        }
    }

    private func toastPill(text: String, color: Color) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(color)
            .clipShape(Capsule())
    }

    private var permissionsRequiredView: some View {
        VStack(spacing: 20) {
            Image(systemName: "video.badge.checkmark")
                .font(.system(size: 50))
                .foregroundColor(.teal)

            Text("Permisos necesarios")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text("FishCam necesita acceso a la cámara, micrófono, reconocimiento de voz y Fotos para grabar tus capturas en modo dashcam.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            HStack(spacing: 12) {
                Button("Volver") { onClose() }
                    .buttonStyle(.bordered)
                    .tint(.white)

                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("Abrir Ajustes")
                        .font(.headline)
                        .foregroundColor(.black)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.teal)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private func requestAllPermissionsAndStart() async {
        let camGranted = await AVCaptureDevice.requestAccess(for: .video)
        let micGranted = await AVCaptureDevice.requestAccess(for: .audio)
        _ = await voiceService.requestAuthorization()
        _ = await PhotoLibraryService.requestAuthorization()

        await MainActor.run {
            self.permissionsGranted = camGranted && micGranted
            self.permissionsChecked = true
            UIDevice.current.isBatteryMonitoringEnabled = true
            refreshDeviceStatus()

            if self.permissionsGranted {
                UIApplication.shared.isIdleTimerDisabled = true
                startServices()
            }
        }
    }

    private func startServices() {
        engine.onAudioSampleBuffer = { [weak voiceService] buffer in
            voiceService?.append(sampleBuffer: buffer)
        }

        engine.onClipSaved = {
            onClipSaved()
        }

        voiceService.isCurrentlyRecordingProvider = { [weak engine] in
            engine?.state == .recording
        }

        voiceService.onCommand = { [weak engine] command in
            switch command {
            case .startRecording:
                engine?.startRecording()
            case .stopRecording:
                engine?.stopRecording()
            }
        }

        volumeTrigger.onTrigger = { [weak engine] in
            engine?.toggleRecording()
        }

        engine.start(with: settings)
        volumeTrigger.start(enabled: settings.volumeTriggerEnabled)

        if settings.voiceEnabled {
            voiceService.startListening(with: settings)
        }
    }

    private func applyAllSettings() {
        engine.applySettings(settings)
        volumeTrigger.setEnabled(settings.volumeTriggerEnabled)
        if settings.voiceEnabled {
            voiceService.startListening(with: settings)
        } else {
            voiceService.stopListening()
        }
    }

    private func refreshDeviceStatus() {
        let level = UIDevice.current.batteryLevel
        batteryPercent = level >= 0 ? Int(round(level * 100)) : 100
        let thermal = ProcessInfo.processInfo.thermalState
        isThermalHot = (thermal == .serious || thermal == .critical)
    }

    private var batteryIconName: String {
        switch batteryPercent {
        case 76...100: return "battery.100"
        case 51...75: return "battery.75"
        case 26...50: return "battery.50"
        case 11...25: return "battery.25"
        default: return "battery.0"
        }
    }

    private func formatElapsed(_ total: Int) -> String {
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
