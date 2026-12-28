import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore
    @EnvironmentObject private var clipLibrary: ClipLibraryService

    let onOpenDashcam: () -> Void
    let onOpenRegisterCatch: () -> Void
    let onOpenSettings: () -> Void
    let onSelectTab: (MainTab) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    anglerProfileCard
                    dashcamLauncherCard
                    statsRow
                    achievementsPreviewCard
                    weeklyMissionsCard
                    registerCatchButton
                }
                .padding(.horizontal, 16)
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
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("Cambiar tema claro u oscuro")

                    Button {
                        onOpenSettings()
                    } label: {
                        Image(systemName: "gearshape.fill")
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
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    private var initials: String {
        let trimmed = settings.anglerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(trimmed.prefix(2)).uppercased().isEmpty ? "FC" : String(trimmed.prefix(2)).uppercased()
    }

    private var anglerProfileCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.teal.opacity(0.16))
                        .frame(width: 46, height: 46)
                    Circle()
                        .stroke(Color.teal.opacity(0.45), lineWidth: 1.5)
                        .frame(width: 46, height: 46)
                    Text(initials)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.teal)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.anglerName)
                        .font(.headline)
                    Text("Nivel \(fishDexStore.level) · \(fishDexStore.rankTitle)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text("\(fishDexStore.totalXP) XP")
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(Capsule())
            }

            VStack(spacing: 6) {
                HStack {
                    Text("Progreso a Nivel \(fishDexStore.level + 1)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(fishDexStore.xpIntoCurrentLevel) / \(fishDexStore.xpPerLevel) XP")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(.tertiarySystemFill))
                            .frame(height: 7)
                        Capsule()
                            .fill(Color.teal)
                            .frame(width: max(8, geo.size.width * fishDexStore.levelProgress), height: 7)
                    }
                }
                .frame(height: 7)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var dashcamLauncherCard: some View {
        Button {
            FeedbackService.lightTap()
            onOpenDashcam()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 48, height: 48)
                    Image(systemName: "video.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("DASHCAM · \(settings.lens.displayLabel) · PRE \(settings.preBufferSeconds)S · \(settings.voiceEnabled ? "VOZ ON" : "MANUAL")")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.85))
                    Text("Iniciar Modo Pesca")
                        .font(.title3.bold())
                        .foregroundColor(.white)
                }

                Spacer()

                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding(18)
            .background(
                LinearGradient(
                    colors: [Color.teal, Color(red: 0.04, green: 0.48, blue: 0.52)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            statTile(
                value: "\(fishDexStore.unlockedSpeciesIds.count)/\(FishCatalog.all.count)",
                label: "FishDex",
                icon: "book.closed.fill"
            ) {
                onSelectTab(.fishdex)
            }

            statTile(
                value: "\(fishDexStore.catches.count)",
                label: "Capturas",
                icon: "fish.fill"
            ) {
                onSelectTab(.fishdex)
            }

            statTile(
                value: "\(max(clipLibrary.clips.count, fishDexStore.totalClipsRecorded))",
                label: "Clips HD",
                icon: "film.stack.fill"
            ) {
                onSelectTab(.clips)
            }
        }
    }

    private func statTile(value: String, label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.teal)
                Text(value)
                    .font(.headline.monospacedDigit())
                    .foregroundColor(.primary)
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var achievementsPreviewCard: some View {
        NavigationLink {
            AchievementsView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("LOGROS")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(fishDexStore.unlockedAchievementsCount)/\(fishDexStore.achievements.count)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundColor(.teal)
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 10) {
                    ForEach(fishDexStore.achievements.prefix(5)) { item in
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(item.isUnlocked ? Color.teal.opacity(0.16) : Color(.tertiarySystemFill))
                                .frame(height: 44)
                            Image(systemName: item.icon)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(item.isUnlocked ? .teal : .secondary.opacity(0.45))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var weeklyMissionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RETOS ACTIVOS")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
                Spacer()
                Image(systemName: "flag.checkered")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            ForEach(fishDexStore.weeklyMissions) { mission in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(mission.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                        Spacer()
                        if mission.isCompleted {
                            Label("Completado", systemImage: "checkmark.circle.fill")
                                .font(.caption.bold())
                                .foregroundColor(.teal)
                        } else {
                            Text("+\(mission.rewardXP) XP")
                                .font(.caption.bold().monospacedDigit())
                                .foregroundColor(.teal)
                        }
                    }

                    ProgressView(value: mission.progress)
                        .tint(.teal)

                    Text("\(mission.current) de \(mission.target)")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)

                if mission.id != fishDexStore.weeklyMissions.last?.id {
                    Divider()
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var registerCatchButton: some View {
        Button {
            FeedbackService.lightTap()
            onOpenRegisterCatch()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 16, weight: .semibold))
                Text("Registrar captura en FishDex")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundColor(.teal)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.teal.opacity(0.45), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
