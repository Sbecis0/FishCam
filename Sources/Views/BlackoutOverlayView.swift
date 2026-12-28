import SwiftUI
import UIKit

/// Pure OLED black overlay with touch-lock and dimmed screen brightness
/// for wearing the iPhone 15 in a chest harness without wasting battery or triggering accidental taps.
struct BlackoutOverlayView: View {
    let state: DashcamState
    let elapsedSeconds: Int
    let startPhrase: String
    let stopPhrase: String
    let voiceEnabled: Bool
    let onUnlock: () -> Void

    @State private var savedBrightness: CGFloat = 0.5
    @State private var isPressingUnlock: Bool = false
    @State private var unlockProgress: CGFloat = 0
    @State private var pulseOpacity: Double = 1.0
    @State private var unlockTimer: Timer?

    private let holdDuration: Double = 1.2

    var body: some View {
        ZStack {
            // Pure black turns off OLED pixels on iPhone 15
            Color.black
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                // Ultra-dim status indicator
                VStack(spacing: 12) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 14, height: 14)
                        .opacity(state == .recording ? pulseOpacity : 0.45)

                    Text(statusTitle)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.32))

                    if state == .recording {
                        Text(formatTime(elapsedSeconds))
                            .font(.system(size: 36, weight: .bold, design: .monospaced))
                            .foregroundColor(.red.opacity(0.65))
                    } else if voiceEnabled {
                        Text("Di «\(startPhrase)» para grabar")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.22))
                    }
                }

                Spacer()

                // Touch-locked hold-to-unlock pill (resists water droplets & jacket rubs)
                VStack(spacing: 10) {
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 230, height: 52)

                        Capsule()
                            .fill(Color.teal.opacity(0.45))
                            .frame(width: max(0, 230 * unlockProgress), height: 52)

                        HStack(spacing: 8) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Mantén pulsado para salir")
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.45))
                        .frame(width: 230, height: 52)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                if !isPressingUnlock {
                                    beginUnlockHold()
                                }
                            }
                            .onEnded { _ in
                                cancelUnlockHold()
                            }
                    )

                    Text("MODO ARNÉS · PANTALLA BLOQUEADA")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.18))
                }
                .padding(.bottom, 44)
            }
        }
        .statusBarHidden(true)
        .onAppear {
            savedBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 0.02
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulseOpacity = 0.25
            }
        }
        .onDisappear {
            cancelUnlockHold()
            UIScreen.main.brightness = savedBrightness
        }
    }

    private var statusColor: Color {
        switch state {
        case .recording: return .red
        case .saving: return .blue
        case .armed: return .green
        case .idle: return .gray
        }
    }

    private var statusTitle: String {
        switch state {
        case .recording: return "GRABANDO · Di «\(stopPhrase)»"
        case .saving: return "GUARDANDO CLIP..."
        case .armed: return "DASHCAM ACTIVA"
        case .idle: return "EN PAUSA"
        }
    }

    private func beginUnlockHold() {
        isPressingUnlock = true
        unlockProgress = 0
        let step: Double = 0.03
        unlockTimer?.invalidate()
        unlockTimer = Timer.scheduledTimer(withTimeInterval: step, repeats: true) { timer in
            unlockProgress += CGFloat(step / holdDuration)
            if unlockProgress >= 1.0 {
                timer.invalidate()
                unlockTimer = nil
                isPressingUnlock = false
                FeedbackService.lightTap()
                onUnlock()
            }
        }
    }

    private func cancelUnlockHold() {
        isPressingUnlock = false
        unlockTimer?.invalidate()
        unlockTimer = nil
        withAnimation(.easeOut(duration: 0.15)) {
            unlockProgress = 0
        }
    }

    private func formatTime(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
