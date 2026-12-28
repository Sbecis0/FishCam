import SwiftUI

enum AchievementFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case unlocked = "Completados"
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
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(fishDexStore.unlockedAchievementsCount) de \(fishDexStore.achievements.count)")
                            .font(.headline.monospacedDigit())
                        Spacer()
                        Text("\(Int(round(Double(fishDexStore.unlockedAchievementsCount) / Double(max(1, fishDexStore.achievements.count)) * 100)))%")
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                    ProgressView(
                        value: Double(fishDexStore.unlockedAchievementsCount),
                        total: Double(max(1, fishDexStore.achievements.count))
                    )
                    .tint(.primary)
                }
                .padding(.vertical, 4)

                Picker("Filtro", selection: $filter) {
                    ForEach(AchievementFilter.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
            }

            Section {
                ForEach(filteredAchievements) { item in
                    HStack(spacing: 14) {
                        Image(systemName: item.icon)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(item.isUnlocked ? .primary : .secondary.opacity(0.45))
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(item.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(item.isUnlocked ? .primary : .secondary)
                                Spacer()
                                if item.isUnlocked {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(.primary)
                                } else {
                                    Text("\(item.current)/\(item.target)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                            }

                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Logros")
        .navigationBarTitleDisplayMode(.large)
    }
}
