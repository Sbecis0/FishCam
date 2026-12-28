import SwiftUI
import AVKit
import Photos

struct ClipsView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore
    @EnvironmentObject private var clipLibrary: ClipLibraryService

    let onOpenDashcam: () -> Void

    @State private var selectedSegment: Int = 0
    @State private var activePlayer: AVPlayer?
    @State private var showPlayerSheet: Bool = false

    private let photoColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Tipo", selection: $selectedSegment) {
                    Text("Vídeos Dashcam").tag(0)
                    Text("Fotos Capturas").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 6)

                if selectedSegment == 0 {
                    videosList
                } else {
                    photosGrid
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Clips y Capturas")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        clipLibrary.refresh(albumName: settings.albumName)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .sheet(isPresented: $showPlayerSheet, onDismiss: {
                activePlayer?.pause()
                activePlayer = nil
            }) {
                if let activePlayer {
                    NavigationStack {
                        VideoPlayer(player: activePlayer)
                            .ignoresSafeArea(edges: .bottom)
                            .onAppear { activePlayer.play() }
                            .navigationTitle("Clip Dashcam")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Cerrar") { showPlayerSheet = false }
                                }
                            }
                    }
                }
            }
            .onAppear {
                clipLibrary.refresh(albumName: settings.albumName)
            }
        }
    }

    private var videosList: some View {
        Group {
            if clipLibrary.isLoading {
                Spacer()
                ProgressView("Cargando clips...")
                Spacer()
            } else if clipLibrary.clips.isEmpty {
                Spacer()
                VStack(spacing: 14) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 42))
                        .foregroundColor(.secondary)
                    Text("Aún no tienes clips grabados")
                        .font(.headline)
                    Text("Abre el Modo Pesca y di «\(settings.startPhrase)» para guardar tu primera picada en el álbum \(settings.albumName).")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    Button {
                        onOpenDashcam()
                    } label: {
                        Label("Abrir Modo Pesca", systemImage: "video.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 11)
                            .background(Color.teal)
                            .clipShape(Capsule())
                    }
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(clipLibrary.clips) { clip in
                            ClipRowView(clip: clip) {
                                playClip(clip)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private var photosGrid: some View {
        let recordsWithPhotos = fishDexStore.catches.filter { $0.photoFilename != nil }
        return Group {
            if recordsWithPhotos.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 42))
                        .foregroundColor(.secondary)
                    Text("Sin fotos de capturas")
                        .font(.headline)
                    Text("Las fotos que subas al registrar peces en tu FishDex aparecerán aquí.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: photoColumns, spacing: 12) {
                        ForEach(recordsWithPhotos) { record in
                            VStack(alignment: .leading, spacing: 6) {
                                if let image = fishDexStore.loadImage(for: record) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 130)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                Text(record.speciesName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(record.summaryMetric)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(10)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private func playClip(_ clip: DashcamClipItem) {
        clipLibrary.loadPlayerItem(for: clip.asset) { item in
            guard let item else { return }
            self.activePlayer = AVPlayer(playerItem: item)
            self.showPlayerSheet = true
        }
    }
}

private struct ClipRowView: View {
    @EnvironmentObject private var clipLibrary: ClipLibraryService
    let clip: DashcamClipItem
    let onPlay: () -> Void

    @State private var thumbnail: UIImage?

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                        .frame(width: 72, height: 54)

                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                        .shadow(radius: 3)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(clip.creationDate.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text("Duración \(clip.formattedDuration)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .onAppear {
            if thumbnail == nil {
                clipLibrary.loadThumbnail(for: clip.asset) { img in
                    self.thumbnail = img
                }
            }
        }
    }
}
