import SwiftUI
import PhotosUI
import UIKit

struct RegisterCatchView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore

    let preselectedSpecies: FishSpecies?

    @Environment(\.dismiss) private var dismiss

    @State private var selectedSpecies: FishSpecies
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var showCameraPicker: Bool = false

    @State private var capturedLive: Bool = false
    @State private var verificationStatus: CatchVerificationStatus = .unverified
    @State private var verificationReason: String = ""

    @State private var lengthText: String = ""
    @State private var weightText: String = ""
    @State private var lureText: String = ""
    @State private var locationText: String = ""
    @State private var notesText: String = ""

    @State private var isIdentifying: Bool = false
    @State private var aiResultNote: String?
    @State private var aiErrorMessage: String?
    @State private var identifiedWithAI: Bool = false

    init(preselectedSpecies: FishSpecies?) {
        self.preselectedSpecies = preselectedSpecies
        _selectedSpecies = State(initialValue: preselectedSpecies ?? FishCatalog.all[0])
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Photo & Anti-Spoofing Verification
                Section {
                    if let selectedImage {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(uiImage: selectedImage)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            HStack(spacing: 6) {
                                Image(systemName: verificationStatus.iconName)
                                    .foregroundColor(verificationStatus.color)
                                Text(verificationStatus.rawValue)
                                    .font(.caption.bold())
                                    .foregroundColor(verificationStatus.color)
                                if !verificationReason.isEmpty {
                                    Text("· \(verificationReason)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                    }

                    HStack(spacing: 12) {
                        Button {
                            showCameraPicker = true
                        } label: {
                            Label("Cámara en directo", systemImage: "camera.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.teal)
                        .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Galería", systemImage: "photo.on.rectangle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    if selectedImage != nil {
                        Button {
                            Task { await runAIIdentification() }
                        } label: {
                            HStack {
                                if isIdentifying {
                                    ProgressView()
                                        .padding(.trailing, 4)
                                    Text("Analizando especie y autenticidad...")
                                } else {
                                    Image(systemName: "checkmark.shield")
                                    Text("Identificar y verificar con IA")
                                        .fontWeight(.semibold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .disabled(isIdentifying)
                    }

                    if let aiResultNote {
                        Label(aiResultNote, systemImage: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundColor(.teal)
                    }

                    if verificationStatus == .flagged {
                        Label("Captura marcada como sospechosa (pantalla, foto impresa o pescadería). Se puede guardar en tu diario personal, pero no suma XP ni cuenta para el FishDex o ranking.", systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundColor(.red)
                    }

                    if let aiErrorMessage {
                        Label(aiErrorMessage, systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundColor(.orange)
                    }
                } header: {
                    Text("Foto y verificación antifalsificación")
                } footer: {
                    Text("Las fotos tomadas en directo con la cámara de FishCam que superan el chequeo anti-pantalla reciben el sello Verificada (+40 XP extra y válidas para ranking).")
                }

                // MARK: - Species Picker (100% offline)
                Section {
                    Picker("Especie", selection: $selectedSpecies) {
                        ForEach(FishCatalog.all) { species in
                            Text("\(species.name) (\(species.environment.displayName))").tag(species)
                        }
                    }
                } header: {
                    Text("Especie (Catálogo offline)")
                } footer: {
                    Text("\(selectedSpecies.scientificName) · \(selectedSpecies.rarity.rawValue)")
                }

                // MARK: - Measurements & Details
                Section {
                    HStack {
                        Text("Talla (cm)")
                        Spacer()
                        TextField("Ej. 45", text: $lengthText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Peso (kg)")
                        Spacer()
                        TextField("Ej. 1.4", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Señuelo / cebo")
                        Spacer()
                        TextField(selectedSpecies.typicalLure, text: $lureText)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Zona / lugar")
                        Spacer()
                        TextField("Opcional", text: $locationText)
                            .multilineTextAlignment(.trailing)
                    }

                    TextField("Notas adicionales", text: $notesText, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Detalles de la captura")
                }
            }
            .navigationTitle("Registrar captura")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        saveCatch()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showCameraPicker) {
                CameraPhotoPicker { img in
                    selectedImage = img
                    capturedLive = true
                    verificationStatus = .liveUnchecked
                    verificationReason = "Tomada en directo"
                    aiResultNote = nil
                    aiErrorMessage = nil
                    identifiedWithAI = false
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run {
                            selectedImage = img
                            capturedLive = false
                            verificationStatus = .unverified
                            verificationReason = "Importada de galería"
                            aiResultNote = nil
                            aiErrorMessage = nil
                            identifiedWithAI = false
                        }
                    }
                }
            }
        }
    }

    private func runAIIdentification() async {
        guard let selectedImage else { return }
        isIdentifying = true
        aiResultNote = nil
        aiErrorMessage = nil

        do {
            let result = try await FishIdentifierService.identify(
                image: selectedImage,
                apiKey: settings.geminiApiKey
            )
            await MainActor.run {
                if let matched = result.matchedSpecies {
                    selectedSpecies = matched
                    identifiedWithAI = true
                    aiResultNote = "\(matched.name) (\(result.confidence)%). \(result.note)"
                } else {
                    aiResultNote = "Detectado: \(result.rawSpeciesName) (\(result.confidence)%). Elige la especie en la lista."
                }

                // Evaluate anti-spoofing status
                if !result.isAuthenticLiveCatch || result.authenticityScore < 70 || result.spoofType != "none" {
                    verificationStatus = .flagged
                    verificationReason = result.authenticityReason
                } else if capturedLive {
                    verificationStatus = .verified
                    verificationReason = "Cámara directa + autenticidad \(result.authenticityScore)%"
                } else {
                    verificationStatus = .unverified
                    verificationReason = "Galería (usa cámara directa para sello Verificada)"
                }

                isIdentifying = false
            }
        } catch {
            await MainActor.run {
                aiErrorMessage = error.localizedDescription
                isIdentifying = false
            }
        }
    }

    private func saveCatch() {
        let parsedLength = Double(lengthText.replacingOccurrences(of: ",", with: "."))
        let parsedWeight = Double(weightText.replacingOccurrences(of: ",", with: "."))

        _ = fishDexStore.addCatch(
            species: selectedSpecies,
            lengthCm: parsedLength,
            weightKg: parsedWeight,
            lure: lureText,
            locationNote: locationText,
            notes: notesText,
            image: selectedImage,
            identifiedWithAI: identifiedWithAI,
            capturedLive: capturedLive,
            verificationStatus: verificationStatus,
            verificationReason: verificationReason
        )
        FeedbackService.playStartCue(enabled: settings.soundAndHapticsEnabled)
        dismiss()
    }
}

private struct CameraPhotoPicker: UIViewControllerRepresentable {
    let onPicked: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraPhotoPicker
        init(_ parent: CameraPhotoPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPicked(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
