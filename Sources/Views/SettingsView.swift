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
                // MARK: - Appearance & Profile
                Section {
                    Picker("Tema", selection: $settings.theme) {
                        ForEach(AppTheme.allCases) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Nombre de pescador")
                        Spacer()
                        TextField("Pescador", text: $settings.anglerName)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(.teal)
                    }
                } header: {
                    Label("Apariencia y Perfil", systemImage: "paintbrush.fill")
                }

                // MARK: - AI Identification (FishDex)
                Section {
                    SecureField("Pega tu clave de Gemini (opcional)", text: $settings.geminiApiKey)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Label("Identificación de peces con IA", systemImage: "sparkles")
                } footer: {
                    Text("Opcional: añade una clave gratuita de Google AI Studio (Gemini) para identificar especies automáticamente con una foto. Sin clave, el FishDex funciona 100 % offline eligiendo de la lista.")
                }

                // MARK: - Dashcam Pre-buffer
                Section {
                    Picker("Segundos previos", selection: $settings.preBufferSeconds) {
                        ForEach(FishCamSettings.preBufferOptions, id: \.self) { sec in
                            Text(sec == 0 ? "0 s" : "\(sec) s").tag(sec)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Label("Modo Dashcam (Pre-grabación)", systemImage: "clock.arrow.circlepath")
                } footer: {
                    Text("Al decir «\(settings.startPhrase)», FishCam incluirá automáticamente los últimos \(settings.preBufferSeconds) s anteriores al aviso.")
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
                                 : "Activa el dictado en español en Ajustes > General > Teclado para uso sin cobertura.")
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
                }
            }
            .navigationTitle("Ajustes")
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
    }
}
