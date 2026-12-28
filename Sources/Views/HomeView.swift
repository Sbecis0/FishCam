import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore
    @EnvironmentObject private var clipLibrary: ClipLibraryService

    let onOpenDashcam: () -> Void
    let onOpenRegisterCatch: () -> Void
    let onOpenSettings: () -> Void
    let onSelectTab: (MainTab) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    anglerHeader
                    dashcamCard
                    metricsBar
                    quickActionsList
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("FishCam")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        FeedbackService.lightTap()
                        settings.cycleTheme()
                    } label: {
                        Image(systemName: themeIcon)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("Cambiar tema")

                    Button {
                        onOpenSettings()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("Ajustes")
                }
            }
        }
    }

    private var themeIcon: String {
        switch settings.theme {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    private var anglerHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.anglerName)
                        .font(.title3.weight(.semibold))
                    Text("Nivel \(fishDexStore.level) · \(fishDexStore.rankTitle)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text("\(fishDexStore.totalXP) XP")
                    .font(.footnote.weight(.medium).monospacedDigit())
                    .foregroundColor(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.tertiarySystemFill))
                        .frame(height: 4)
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: max(6, geo.size.width * fishDexStore.levelProgress), height: 4)
                }
            }
            .frame(height: 4)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var dashcamCard: some View {
        let bg = colorScheme == .dark ? Color.white : Color.black
        let fg = colorScheme == .dark ? Color.black : Color.white

        return Button {
            FeedbackService.lightTap()
            onOpenDashcam()
        } label: {
            HStack(spacing: 14) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Modo Pesca")
                        .font(.headline)
                        .foregroundColor(fg)
                    Text("\(settings.lens.displayLabel) · Pre \(settings.preBufferSeconds) s · \(settings.voiceEnabled ? "Voz activa" : "Manual")")
                        .font(.caption)
                        .foregroundColor(fg.opacity(0.68))
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(fg.opacity(0.85))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var metricsBar: some View {
        HStack(spacing: 0) {
            metricCell(
                value: "\(fishDexStore.unlockedSpeciesIds.count)/\(FishCatalog.all.count)",
                label: "Especies"
            ) { onSelectTab(.fishdex) }

            Divider()
                .frame(height: 28)

            metricCell(
                value: "\(fishDexStore.validCatches.count)",
                label: "Capturas"
            ) { onSelectTab(.fishdex) }

            Divider()
                .frame(height: 28)

            metricCell(
                value: "\(max(clipLibrary.clips.count, fishDexStore.totalClipsRecorded))",
                label: "Clips"
            ) { onSelectTab(.clips) }
        }
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func metricCell(value: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text(value)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundColor(.primary)
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private var quickActionsList: some View {
        VStack(spacing: 0) {
            Button {
                FeedbackService.lightTap()
                onOpenRegisterCatch()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "camera")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Registrar captura")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                        Text("Foto en directo o catálogo offline")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.leading, 52)

            NavigationLink {
                AchievementsView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "rosette")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Logros")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                        Text("\(fishDexStore.unlockedAchievementsCount) de \(fishDexStore.achievements.count) completados")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
