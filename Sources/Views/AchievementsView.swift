import SwiftUI

enum AchievementFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case unlocked = "Desbloqueados"
    case locked = "Pendientes"

    var id: String { rawValue }
}

struct AchievementsView: View {
    @EnvironmentObject private var fishDexStore: FishDexStore
    @State private var filter: AchievementFilter = .all

    private var filteredAchievements: [Achievement] {
        fishDexStore.achievements.filter { item in
            switch filter {
            case .all: return true
            case .unlocked: return item.isUnlocked
            case .locked: return !item.isUnlocked
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard
                filterBar

                LazyVStack(spacing: 10) {
                    ForEach(filteredAchievements) { item in
                        achievementRow(item)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Logros")
        .navigationBarTitleDisplayMode(.large)
    }

    private var summaryCard: some View {
        let unlocked = fishDexStore.unlockedAchievementsCount
        let total = fishDexStore.achievements.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(unlocked) de \(total) logros completados")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int(round(Double(unlocked) / Double(max(1, total)) * 100)))%")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundColor(.teal)
            }
            ProgressView(value: Double(unlocked), total: Double(max(1, total)))
                .tint(.teal)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(AchievementFilter.allCases) { option in
                let isSelected = (filter == option)
                Button {
                    FeedbackService.lightTap()
                    filter = option
                } label: {
                    Text(option.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(isSelected ? .white : .secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(isSelected ? Color.teal : Color(.secondarySystemGroupedBackground))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    private func achievementRow(_ item: Achievement) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(item.isUnlocked ? Color.teal.opacity(0.16) : Color(.tertiarySystemFill))
                    .frame(width: 48, height: 48)
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(item.isUnlocked ? .teal : .secondary.opacity(0.6))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(item.isUnlocked ? .primary : .secondary)
                    Spacer()
                    if item.isUnlocked {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundColor(.teal)
                    } else {
                        Text("+\(item.rewardXP) XP")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                }

                Text(item.subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if !item.isUnlocked {
                    HStack(spacing: 8) {
                        ProgressView(value: item.progress)
                            .tint(.teal)
                        Text("\(item.current)/\(item.target)")
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
