import Foundation
import UIKit
import Combine

struct WeeklyMission: Identifiable {
    let id: String
    let title: String
    let current: Int
    let target: Int
    let rewardXP: Int

    var progress: Double {
        guard target > 0 else { return 1 }
        return min(1.0, Double(current) / Double(target))
    }

    var isCompleted: Bool { current >= target }
}

struct Achievement: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let current: Int
    let target: Int
    let rewardXP: Int

    var isUnlocked: Bool { current >= target }

    var progress: Double {
        guard target > 0 else { return 1 }
        return min(1.0, Double(current) / Double(target))
    }
}

final class FishDexStore: ObservableObject {
    @Published private(set) var catches: [CatchRecord] = []
    @Published private(set) var totalClipsRecorded: Int = 0

    private let catchesFileURL: URL
    private let photosDirectoryURL: URL
    private let clipsCountKey = "fishcam.totalClipsRecorded"

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.catchesFileURL = docs.appendingPathComponent("fishdex_catches.json")
        self.photosDirectoryURL = docs.appendingPathComponent("FishDexPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: photosDirectoryURL, withIntermediateDirectories: true)

        self.totalClipsRecorded = UserDefaults.standard.integer(forKey: clipsCountKey)
        loadCatches()
    }

    // MARK: - Actions

    func addCatch(
        species: FishSpecies,
        lengthCm: Double?,
        weightKg: Double?,
        lure: String,
        locationNote: String,
        notes: String,
        image: UIImage?,
        identifiedWithAI: Bool,
        capturedLive: Bool,
        verificationStatus: CatchVerificationStatus,
        verificationReason: String
    ) -> Int {
        let wasUnlocked = unlockedSpeciesIds.contains(species.id)
        let prevBest = personalBest(for: species.id)
        let isNewPB = isBetterRecord(lengthCm: lengthCm, weightKg: weightKg, than: prevBest)

        var savedFilename: String?
        if let image, let data = image.jpegData(compressionQuality: 0.82) {
            let filename = "catch_\(UUID().uuidString).jpg"
            let url = photosDirectoryURL.appendingPathComponent(filename)
            if (try? data.write(to: url)) != nil {
                savedFilename = filename
            }
        }

        let record = CatchRecord(
            id: UUID(),
            speciesId: species.id,
            speciesName: species.name,
            date: Date(),
            lengthCm: lengthCm,
            weightKg: weightKg,
            lure: lure.trimmingCharacters(in: .whitespacesAndNewlines),
            locationNote: locationNote.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            photoFilename: savedFilename,
            identifiedWithAI: identifiedWithAI,
            capturedLive: capturedLive,
            verificationStatus: verificationStatus,
            verificationReason: verificationReason
        )

        catches.insert(record, at: 0)
        saveCatches()

        guard verificationStatus.countsForProgression else {
            return 0
        }

        var earnedXP = 60
        if verificationStatus == .verified { earnedXP += 40 }
        if !wasUnlocked { earnedXP += species.rarity.unlockXP }
        if isNewPB && wasUnlocked { earnedXP += 100 }
        return earnedXP
    }

    func deleteCatch(_ record: CatchRecord) {
        if let filename = record.photoFilename {
            let url = photosDirectoryURL.appendingPathComponent(filename)
            try? FileManager.default.removeItem(at: url)
        }
        catches.removeAll { $0.id == record.id }
        saveCatches()
    }

    func recordDashcamClipSaved() {
        totalClipsRecorded += 1
        UserDefaults.standard.set(totalClipsRecorded, forKey: clipsCountKey)
    }

    func loadImage(for record: CatchRecord) -> UIImage? {
        guard let filename = record.photoFilename else { return nil }
        let url = photosDirectoryURL.appendingPathComponent(filename)
        return UIImage(contentsOfFile: url.path)
    }

    func latestPhoto(for speciesId: Int) -> UIImage? {
        for record in catches where record.speciesId == speciesId && record.verificationStatus.countsForProgression {
            if let img = loadImage(for: record) {
                return img
            }
        }
        return nil
    }

    // MARK: - Progression & Stats

    var validCatches: [CatchRecord] {
        catches.filter { $0.verificationStatus.countsForProgression }
    }

    var unlockedSpeciesIds: Set<Int> {
        Set(validCatches.map { $0.speciesId })
    }

    var achievements: [Achievement] {
        let unlockedIds = unlockedSpeciesIds
        let seaSpeciesCount = unlockedIds.filter { FishCatalog.species(byId: $0)?.environment == .sea }.count
        let freshSpeciesCount = unlockedIds.filter { FishCatalog.species(byId: $0)?.environment == .freshwater }.count
        let trophySpeciesCount = unlockedIds.filter { FishCatalog.species(byId: $0)?.rarity == .trophy }.count
        let measuredCount = validCatches.filter { ($0.lengthCm ?? 0) > 0 || ($0.weightKg ?? 0) > 0 }.count
        let bothEnvs = (seaSpeciesCount > 0 && freshSpeciesCount > 0) ? 1 : 0

        return [
            Achievement(id: "first_catch", title: "Primera Captura", subtitle: "Registra tu primer pez en el FishDex", icon: "fish.fill", current: min(validCatches.count, 1), target: 1, rewardXP: 100),
            Achievement(id: "first_clip", title: "Estreno Dashcam", subtitle: "Guarda tu primer clip con el Modo Pesca", icon: "video.fill", current: min(totalClipsRecorded, 1), target: 1, rewardXP: 100),
            Achievement(id: "collector_5", title: "Coleccionista", subtitle: "Desbloquea 5 especies distintas", icon: "square.grid.2x2.fill", current: min(unlockedIds.count, 5), target: 5, rewardXP: 200),
            Achievement(id: "half_dex", title: "Experto del FishDex", subtitle: "Desbloquea 12 especies del catálogo", icon: "book.closed.fill", current: min(unlockedIds.count, 12), target: 12, rewardXP: 400),
            Achievement(id: "sea_angler", title: "Pescador de Mar", subtitle: "Captura 3 especies distintas de mar", icon: "water.waves", current: min(seaSpeciesCount, 3), target: 3, rewardXP: 200),
            Achievement(id: "fresh_angler", title: "Agua Dulce", subtitle: "Captura 3 especies distintas de río o embalse", icon: "drop.fill", current: min(freshSpeciesCount, 3), target: 3, rewardXP: 200),
            Achievement(id: "all_rounder", title: "Todo Terreno", subtitle: "Captura al menos una especie de mar y otra de agua dulce", icon: "globe.europe.africa.fill", current: bothEnvs, target: 1, rewardXP: 150),
            Achievement(id: "trophy_hunter", title: "Cazador de Trofeos", subtitle: "Desbloquea una especie de rareza Trofeo", icon: "trophy.fill", current: min(trophySpeciesCount, 1), target: 1, rewardXP: 350),
            Achievement(id: "measured_3", title: "Metro y Báscula", subtitle: "Registra 3 capturas con talla o peso", icon: "ruler.fill", current: min(measuredCount, 3), target: 3, rewardXP: 150),
            Achievement(id: "director_10", title: "Director de Pesca", subtitle: "Graba 10 clips con la Dashcam", icon: "film.stack.fill", current: min(totalClipsRecorded, 10), target: 10, rewardXP: 300)
        ]
    }

    var unlockedAchievementsCount: Int {
        achievements.filter { $0.isUnlocked }.count
    }

    var totalXP: Int {
        var xp = totalClipsRecorded * 40
        xp += validCatches.count * 60
        xp += validCatches.filter { $0.verificationStatus == .verified }.count * 40
        for id in unlockedSpeciesIds {
            if let species = FishCatalog.species(byId: id) {
                xp += species.rarity.unlockXP
            }
        }
        for ach in achievements where ach.isUnlocked {
            xp += ach.rewardXP
        }
        return xp
    }

    let xpPerLevel: Int = 350

    var level: Int {
        1 + (totalXP / xpPerLevel)
    }

    var xpIntoCurrentLevel: Int {
        totalXP % xpPerLevel
    }

    var levelProgress: Double {
        Double(xpIntoCurrentLevel) / Double(xpPerLevel)
    }

    var rankTitle: String {
        switch level {
        case 1...2: return "Aprendiz de Orilla"
        case 3...5: return "Pescador Activo"
        case 6...9: return "Cazador de Costa"
        case 10...14: return "Maestro de Spinning"
        default: return "Leyenda del Agua"
        }
    }

    var weeklyMissions: [WeeklyMission] {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let recentCatches = validCatches.filter { $0.date >= sevenDaysAgo }
        let recentUniqueSpecies = Set(recentCatches.map { $0.speciesId }).count
        let measuredCatches = recentCatches.filter { ($0.lengthCm ?? 0) > 0 || ($0.weightKg ?? 0) > 0 }.count

        return [
            WeeklyMission(
                id: "species_week",
                title: "Registra 2 especies distintas esta semana",
                current: min(recentUniqueSpecies, 2),
                target: 2,
                rewardXP: 250
            ),
            WeeklyMission(
                id: "clips_dashcam",
                title: "Graba 3 picadas con la Dashcam",
                current: min(totalClipsRecorded, 3),
                target: 3,
                rewardXP: 150
            ),
            WeeklyMission(
                id: "measured_catch",
                title: "Registra una captura con talla o peso",
                current: min(measuredCatches, 1),
                target: 1,
                rewardXP: 100
            )
        ]
    }

    func catches(for speciesId: Int) -> [CatchRecord] {
        catches.filter { $0.speciesId == speciesId }
    }

    func personalBest(for speciesId: Int) -> CatchRecord? {
        let list = validCatches.filter { $0.speciesId == speciesId }
        guard !list.isEmpty else { return nil }
        return list.max { lhs, rhs in
            let lScore = (lhs.weightKg ?? 0) * 100 + (lhs.lengthCm ?? 0)
            let rScore = (rhs.weightKg ?? 0) * 100 + (rhs.lengthCm ?? 0)
            return lScore < rScore
        }
    }

    private func isBetterRecord(lengthCm: Double?, weightKg: Double?, than existing: CatchRecord?) -> Bool {
        guard let existing else { return (lengthCm ?? 0) > 0 || (weightKg ?? 0) > 0 }
        let newScore = (weightKg ?? 0) * 100 + (lengthCm ?? 0)
        let oldScore = (existing.weightKg ?? 0) * 100 + (existing.lengthCm ?? 0)
        return newScore > oldScore && newScore > 0
    }

    // MARK: - Persistence

    private func loadCatches() {
        guard let data = try? Data(contentsOf: catchesFileURL),
              let decoded = try? JSONDecoder().decode([CatchRecord].self, from: data) else {
            return
        }
        self.catches = decoded
    }

    private func saveCatches() {
        guard let data = try? JSONEncoder().encode(catches) else { return }
        try? data.write(to: catchesFileURL, options: [.atomic])
    }
}
