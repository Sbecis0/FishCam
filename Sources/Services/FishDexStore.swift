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
        identifiedWithAI: Bool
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
            identifiedWithAI: identifiedWithAI
        )

        catches.insert(record, at: 0)
        saveCatches()

        var earnedXP = 60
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
        for record in catches where record.speciesId == speciesId {
            if let img = loadImage(for: record) {
                return img
            }
        }
        return nil
    }

    // MARK: - Progression & Stats

    var unlockedSpeciesIds: Set<Int> {
        Set(catches.map { $0.speciesId })
    }

    var totalXP: Int {
        var xp = totalClipsRecorded * 40
        xp += catches.count * 60
        for id in unlockedSpeciesIds {
            if let species = FishCatalog.species(byId: id) {
                xp += species.rarity.unlockXP
            }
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
        let recentCatches = catches.filter { $0.date >= sevenDaysAgo }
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
        let list = catches(for: speciesId)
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
