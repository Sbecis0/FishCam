import SwiftUI

enum FishDexFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case sea = "Mar"
    case freshwater = "Agua dulce"
    case unlocked = "Capturados"

    var id: String { rawValue }
}

struct FishDexView: View {
    @EnvironmentObject private var fishDexStore: FishDexStore
    let onOpenRegisterCatch: (FishSpecies?) -> Void

    @State private var filter: FishDexFilter = .all
    @State private var searchText: String = ""
    @State private var selectedSpecies: FishSpecies?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var filteredSpecies: [FishSpecies] {
        FishCatalog.all.filter { species in
            let matchesFilter: Bool
            switch filter {
            case .all: matchesFilter = true
            case .sea: matchesFilter = species.environment == .sea
            case .freshwater: matchesFilter = species.environment == .freshwater
            case .unlocked: matchesFilter = fishDexStore.unlockedSpeciesIds.contains(species.id)
            }

            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = trimmed.isEmpty ||
                species.name.localizedCaseInsensitiveContains(trimmed) ||
                species.scientificName.localizedCaseInsensitiveContains(trimmed)

            return matchesFilter && matchesSearch
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    progressHeader
                    filterBar

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredSpecies) { species in
                            speciesCard(species)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("FishDex")
            .searchable(text: $searchText, prompt: "Buscar especie")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onOpenRegisterCatch(nil)
                    } label: {
                        Label("Registrar", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $selectedSpecies) { species in
                SpeciesDetailView(
                    species: species,
                    onRegisterNew: {
                        selectedSpecies = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onOpenRegisterCatch(species)
                        }
                    }
                )
            }
        }
    }

    private var progressHeader: some View {
        let unlocked = fishDexStore.unlockedSpeciesIds.count
        let total = FishCatalog.all.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(unlocked) de \(total) especies desbloqueadas")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int(round(Double(unlocked) / Double(max(1, total)) * 100)))%")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundColor(.teal)
            }
            ProgressView(value: Double(unlocked), total: Double(total))
                .tint(.teal)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FishDexFilter.allCases) { item in
                    let isSelected = (filter == item)
                    Button {
                        FeedbackService.lightTap()
                        filter = item
                    } label: {
                        Text(item.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(isSelected ? .white : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(isSelected ? Color.teal : Color(.secondarySystemGroupedBackground))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func speciesCard(_ species: FishSpecies) -> some View {
        let isUnlocked = fishDexStore.unlockedSpeciesIds.contains(species.id)
        let pb = fishDexStore.personalBest(for: species.id)
        let photo = isUnlocked ? fishDexStore.latestPhoto(for: species.id) : nil

        return Button {
            selectedSpecies = species
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(species.formattedNumber)
                        .font(.caption2.monospaced())
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(species.rarity.rawValue)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(species.rarity.color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(species.rarity.color.opacity(0.14))
                        .clipShape(Capsule())
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                        .frame(height: 86)

                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 86)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else if isUnlocked {
                        Image(systemName: "fish.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.teal)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.secondary.opacity(0.5))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(isUnlocked ? species.name : "Sin descubrir")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(isUnlocked ? .primary : .secondary)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        if let pb {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.orange)
                            Text(pb.summaryMetric)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        } else {
                            Text(species.environment.displayName)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .opacity(isUnlocked ? 1.0 : 0.78)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct SpeciesDetailView: View {
    @EnvironmentObject private var fishDexStore: FishDexStore
    let species: FishSpecies
    let onRegisterNew: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let records = fishDexStore.catches(for: species.id)
        let isUnlocked = !records.isEmpty
        let pb = fishDexStore.personalBest(for: species.id)
        let latestPhoto = fishDexStore.latestPhoto(for: species.id)

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Header media
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                            .frame(height: 190)

                        if let latestPhoto {
                            Image(uiImage: latestPhoto)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 190)
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        } else {
                            VStack(spacing: 10) {
                                Image(systemName: isUnlocked ? "fish.fill" : "lock.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(isUnlocked ? .teal : .secondary)
                                Text(isUnlocked ? "Sin foto en esta captura" : "Especie bloqueada")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    // Title & rarity
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            Text(species.formattedNumber)
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                            Text(species.rarity.rawValue)
                                .font(.caption.bold())
                                .foregroundColor(species.rarity.color)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(species.rarity.color.opacity(0.15))
                                .clipShape(Capsule())
                            Text(species.environment.displayName)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Text(species.name)
                            .font(.title2.bold())
                        Text(species.scientificName)
                            .font(.subheadline.italic())
                            .foregroundColor(.secondary)
                    }

                    // Info card
                    VStack(spacing: 10) {
                        infoRow(label: "Récord personal", value: pb?.summaryMetric ?? "Sin registrar")
                        Divider()
                        infoRow(label: "Capturas totales", value: "\(records.count)")
                        Divider()
                        infoRow(label: "Señuelo / cebo", value: species.typicalLure)
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Consejo de pesca")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            Text(species.tip)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // CTA to log catch
                    Button {
                        onRegisterNew()
                    } label: {
                        Label("Registrar captura de \(species.name)", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.teal)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Catch history for this species
                    if !records.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("HISTORIAL")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)

                            ForEach(records) { rec in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(rec.summaryMetric)
                                            .font(.subheadline.weight(.semibold))
                                        Text(rec.date.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        if !rec.lure.isEmpty {
                                            Text(rec.lure)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if rec.identifiedWithAI {
                                        Label("IA", systemImage: "sparkles")
                                            .font(.caption2.bold())
                                            .foregroundColor(.teal)
                                    }
                                }
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
    }
}
