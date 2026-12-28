import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: FishCamSettings
    let isOfflineSpeechSupported: Bool
    let isUltraWideAvailable: Bool
    let onApplyChanges: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Dashcam Pre-buffer
                Section {
                    Picker("Segundos previos", selection: $settings.preBufferSeconds) {
                        ForEach(FishCamSettings.preBufferOptions, id: \.self) { sec in
                            Text(sec == 0 ? "Desactivado (0 s)" : "\(sec) segundos").tag(sec)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Label("Modo Dashcam (Pre-grabación)", systemImage: "clock.arrow.circlepath")
                } footer: {
                    Text("Cuando digas «\(settings.startPhrase)», FishCam incluirá automáticamente los últimos \(settings.preBufferSeconds) s anteriores al aviso para que nunca te pierdas la picada.")
                }

                // MARK: - Camera & Video
                Section {
                    if isUltraWideAvailable {
                        Picker("Lente", selection: $settings.lens) {
                            ForEach(LensOption.allCases) { option in
                                Text(option.displayLabel).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Picker("Calidad y FPS", selection: $settings.quality) {
                        ForEach(VideoQuality.allCases) { q in
                            Text(q.displayName).tag(q)
                        }
                    }

                    Picker("Orientación del vídeo", selection: $settings.orientation) {
                        ForEach(RecordingOrientation.allCases) { ori in
                            Text(ori.displayName).tag(ori)
                        }
                    }

                    Picker("Duración máxima por clip", selection: $settings.maxClipSeconds) {
                        ForEach(FishCamSettings.maxClipOptions, id: \.self) { sec in
                            Text(FishCamSettings.maxClipLabel(for: sec)).tag(sec)
                        }
                    }

                    Toggle("Estabilización cinemática", isOn: $settings.stabilizationEnabled)
                } header: {
                    Label("Cámara y Vídeo", systemImage: "video.fill")
                } footer: {
                    Text("1080p a 30 fps con lente 0,5x es el punto óptimo para grabar durante horas en el arnés sin calentar el iPhone.")
                }

                // MARK: - Offline Voice Commands
                Section {
                    Toggle("Control por voz", isOn: $settings.voiceEnabled)

                    if settings.voiceEnabled {
                        HStack {
                            Text("Empezar a grabar")
                            Spacer()
                            TextField("lo tengo", text: $settings.startPhrase)
                                .multilineTextAlignment(.trailing)
                                .foregroundColor(.teal)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        HStack {
                            Text("Parar grabación")
                            Spacer()
                            TextField("parar", text: $settings.stopPhrase)
                                .multilineTextAlignment(.trailing)
                                .foregroundColor(.red)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        Toggle("Forzar modo 100 % sin internet", isOn: $settings.offlineOnlySpeech)

                        HStack(spacing: 8) {
                            Image(systemName: isOfflineSpeechSupported ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundColor(isOfflineSpeechSupported ? .green : .orange)
                            Text(isOfflineSpeechSupported
                                 ? "Reconocimiento offline en español disponible en este iPhone."
                                 : "Activa el dictado en español en Ajustes > General > Teclado para usar voz sin cobertura.")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Label("Comandos de Voz", systemImage: "waveform.and.mic")
                }

                // MARK: - Angler Comfort
                Section {
                    Toggle("Pitidos y vibración al grabar/parar", isOn: $settings.soundAndHapticsEnabled)
                    Toggle("Botón de volumen / mando Bluetooth", isOn: $settings.volumeTriggerEnabled)

                    HStack {
                        Text("Álbum en Fotos")
                        Spacer()
                        TextField("FishCam", text: $settings.albumName)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Label("Comodidad en Pesca", systemImage: "figure.fishing")
                } footer: {
                    Text("El botón de volumen sirve como respaldo si hace mucho viento y también funciona con disparadores Bluetooth de muñeca.")
                }

                // MARK: - Quick Tips
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        tipRow(icon: "moon.fill", text: "Activa «Modo Arnés» antes de empezar a pescar: apaga los píxeles OLED y bloquea toques por agua o ropa.")
                        tipRow(icon: "speaker.wave.2.fill", text: "Sube un poco el volumen para oír el pitido de inicio/fin sin mirar el pecho.")
                        tipRow(icon: "sun.max.fill", text: "Si hace mucho sol y calor, usa 1080p 30 fps o 720p 30 fps para alargar la batería toda la jornada.")
                    }
                    .padding(.vertical, 4)
                } header: {
                    Label("Consejos rápidos", systemImage: "lightbulb.fill")
                }
            }
            .navigationTitle("Ajustes de FishCam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") {
                        onApplyChanges()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.teal)
                .frame(width: 18)
                .padding(.top, 2)
            Text(text)
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }
}
