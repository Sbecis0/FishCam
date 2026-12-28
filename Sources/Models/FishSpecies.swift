import Foundation
import SwiftUI

enum WaterEnvironment: String, Codable, CaseIterable, Identifiable {
    case sea = "mar"
    case freshwater = "dulce"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sea: return "Mar"
        case .freshwater: return "Agua dulce"
        }
    }
}

enum FishRarity: String, Codable, CaseIterable {
    case common = "Común"
    case uncommon = "Poco común"
    case rare = "Raro"
    case trophy = "Trofeo"

    var color: Color {
        switch self {
        case .common: return .secondary
        case .uncommon: return .teal
        case .rare: return .purple
        case .trophy: return .orange
        }
    }

    var unlockXP: Int {
        switch self {
        case .common: return 150
        case .uncommon: return 200
        case .rare: return 275
        case .trophy: return 400
        }
    }
}

struct FishSpecies: Identifiable, Hashable {
    let id: Int
    let name: String
    let scientificName: String
    let environment: WaterEnvironment
    let rarity: FishRarity
    let typicalLure: String
    let tip: String

    var formattedNumber: String {
        String(format: "#%03d", id)
    }
}

enum CatchVerificationStatus: String, Codable {
    case verified = "Verificada"
    case liveUnchecked = "Cámara directa"
    case unverified = "Sin verificar"
    case flagged = "Sospechosa"

    var iconName: String {
        switch self {
        case .verified: return "checkmark.shield.fill"
        case .liveUnchecked: return "camera.fill"
        case .unverified: return "photo"
        case .flagged: return "exclamationmark.shield.fill"
        }
    }

    var color: Color {
        switch self {
        case .verified: return .green
        case .liveUnchecked: return .teal
        case .unverified: return .secondary
        case .flagged: return .red
        }
    }

    var countsForProgression: Bool {
        self != .flagged
    }
}

struct CatchRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let speciesId: Int
    let speciesName: String
    let date: Date
    let lengthCm: Double?
    let weightKg: Double?
    let lure: String
    let locationNote: String
    let notes: String
    let photoFilename: String?
    let identifiedWithAI: Bool
    let capturedLive: Bool
    let verificationStatus: CatchVerificationStatus
    let verificationReason: String

    init(
        id: UUID,
        speciesId: Int,
        speciesName: String,
        date: Date,
        lengthCm: Double?,
        weightKg: Double?,
        lure: String,
        locationNote: String,
        notes: String,
        photoFilename: String?,
        identifiedWithAI: Bool,
        capturedLive: Bool = false,
        verificationStatus: CatchVerificationStatus = .unverified,
        verificationReason: String = ""
    ) {
        self.id = id
        self.speciesId = speciesId
        self.speciesName = speciesName
        self.date = date
        self.lengthCm = lengthCm
        self.weightKg = weightKg
        self.lure = lure
        self.locationNote = locationNote
        self.notes = notes
        self.photoFilename = photoFilename
        self.identifiedWithAI = identifiedWithAI
        self.capturedLive = capturedLive
        self.verificationStatus = verificationStatus
        self.verificationReason = verificationReason
    }

    enum CodingKeys: String, CodingKey {
        case id, speciesId, speciesName, date, lengthCm, weightKg, lure, locationNote, notes, photoFilename, identifiedWithAI, capturedLive, verificationStatus, verificationReason
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        speciesId = try c.decode(Int.self, forKey: .speciesId)
        speciesName = try c.decode(String.self, forKey: .speciesName)
        date = try c.decode(Date.self, forKey: .date)
        lengthCm = try c.decodeIfPresent(Double.self, forKey: .lengthCm)
        weightKg = try c.decodeIfPresent(Double.self, forKey: .weightKg)
        lure = try c.decodeIfPresent(String.self, forKey: .lure) ?? ""
        locationNote = try c.decodeIfPresent(String.self, forKey: .locationNote) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        photoFilename = try c.decodeIfPresent(String.self, forKey: .photoFilename)
        identifiedWithAI = try c.decodeIfPresent(Bool.self, forKey: .identifiedWithAI) ?? false
        capturedLive = try c.decodeIfPresent(Bool.self, forKey: .capturedLive) ?? false
        verificationStatus = try c.decodeIfPresent(CatchVerificationStatus.self, forKey: .verificationStatus) ?? .unverified
        verificationReason = try c.decodeIfPresent(String.self, forKey: .verificationReason) ?? ""
    }

    var summaryMetric: String {
        var parts: [String] = []
        if let cm = lengthCm, cm > 0 {
            parts.append(String(format: "%.0f cm", cm))
        }
        if let kg = weightKg, kg > 0 {
            parts.append(String(format: "%.2f kg", kg))
        }
        return parts.isEmpty ? "Sin medida" : parts.joined(separator: " · ")
    }
}

enum FishCatalog {
    static let all: [FishSpecies] = [
        // MARK: - Mar (12 especies de España)
        FishSpecies(id: 1, name: "Lubina", scientificName: "Dicentrarchus labrax", environment: .sea, rarity: .uncommon, typicalLure: "Vinilo blanco / Minnow 12 cm", tip: "Muy activa al amanecer y atardecer en espigones, playas y desembocaduras."),
        FishSpecies(id: 2, name: "Dorada", scientificName: "Sparus aurata", environment: .sea, rarity: .uncommon, typicalLure: "Cangrejo / Tita / Coreano", tip: "Busca fondos mixtos de arena y roca; suele dar toques sutiles antes de clavar."),
        FishSpecies(id: 3, name: "Sargo", scientificName: "Diplodus sargus", environment: .sea, rarity: .common, typicalLure: "Gamba / Gusano / Microjig", tip: "Aprovecha las zonas de espuma rompiendo contra las rocas."),
        FishSpecies(id: 4, name: "Baila", scientificName: "Dicentrarchus punctatus", environment: .sea, rarity: .uncommon, typicalLure: "Paseante / Vinilo 8-10 cm", tip: "Frecuente en playas arenosas y zonas someras; muy peleona a spinning ligero."),
        FishSpecies(id: 5, name: "Jurel", scientificName: "Trachurus trachurus", environment: .sea, rarity: .common, typicalLure: "Jig metálico 10-20 g", tip: "Se mueve en bancos cerca de puertos y luces al caer la tarde."),
        FishSpecies(id: 6, name: "Caballa", scientificName: "Scomber scombrus", environment: .sea, rarity: .common, typicalLure: "Jig metálico / Plumas", tip: "Recogida rápida a media agua; ataques muy eléctricos."),
        FishSpecies(id: 7, name: "Anjova", scientificName: "Pomatomus saltatrix", environment: .sea, rarity: .rare, typicalLure: "Popper / Paseante grande", tip: "Depredador agresivo en superficie; usa bajo de fluorocarbono grueso."),
        FishSpecies(id: 8, name: "Palometón", scientificName: "Lichia amia", environment: .sea, rarity: .trophy, typicalLure: "Paseante 15-18 cm / Vivo", tip: "Patrulla playas abiertas y bocanas en meses cálidos con carreras largas."),
        FishSpecies(id: 9, name: "Dentón", scientificName: "Dentex dentex", environment: .sea, rarity: .trophy, typicalLure: "Jig lento / Vinilo de fondo", tip: "Habita piedras profundas y caídas; picada seca y potente."),
        FishSpecies(id: 10, name: "Pargo", scientificName: "Pagrus pagrus", environment: .sea, rarity: .rare, typicalLure: "Tai Rubber / Inchiku", tip: "Fondos rocosos y cascajo; combate firme hasta la superficie."),
        FishSpecies(id: 11, name: "Espetón", scientificName: "Sphyraena sphyraena", environment: .sea, rarity: .uncommon, typicalLure: "Long jerk 14-17 cm", tip: "Más activo al anochecer en bocanas de puertos y espigones."),
        FishSpecies(id: 12, name: "Bacoreta", scientificName: "Euthynnus alletteratus", environment: .sea, rarity: .trophy, typicalLure: "Jig 20-40 g", tip: "Busca pajareras en superficie; regula bien el freno antes del combate."),

        // MARK: - Agua dulce (12 especies de España)
        FishSpecies(id: 13, name: "Black Bass", scientificName: "Micropterus salmoides", environment: .freshwater, rarity: .common, typicalLure: "Senko Texas / Crankbait", tip: "Se oculta junto a ramas sumergidas, algas y cortados de embalse."),
        FishSpecies(id: 14, name: "Lucio", scientificName: "Esox lucius", environment: .freshwater, rarity: .rare, typicalLure: "Swimbait / Spinnerbait", tip: "Emboscador de orillas con vegetación; imprescindible bajo resistente a dientes."),
        FishSpecies(id: 15, name: "Trucha Común", scientificName: "Salmo trutta", environment: .freshwater, rarity: .rare, typicalLure: "Cucharilla / Mosca / Minnow", tip: "Ríos fríos y oxigenados; acércate con sigilo desde aguas abajo."),
        FishSpecies(id: 16, name: "Trucha Arcoíris", scientificName: "Oncorhynchus mykiss", environment: .freshwater, rarity: .common, typicalLure: "Cucharilla / Microvinilo", tip: "Activa en corrientes y pozas; saltos acrobáticos al clavar."),
        FishSpecies(id: 17, name: "Carpa Común", scientificName: "Cyprinus carpio", environment: .freshwater, rarity: .common, typicalLure: "Maíz / Boilies", tip: "Busca zonas tranquilas con fango o algas donde hoza el fondo."),
        FishSpecies(id: 18, name: "Barbo Común", scientificName: "Luciobarbus bocagei", environment: .freshwater, rarity: .uncommon, typicalLure: "Maíz / Ninfa / Crankbait pequeño", tip: "Potente en corrientes y reculas; gran resistencia en equipos ligeros."),
        FishSpecies(id: 19, name: "Lucioperca", scientificName: "Sander lucioperca", environment: .freshwater, rarity: .rare, typicalLure: "Vinilo con cabeza plomada", tip: "Prefiere aguas turbias, poca luz y estructuras profundas del embalse."),
        FishSpecies(id: 20, name: "Siluro", scientificName: "Silurus glanis", environment: .freshwater, rarity: .trophy, typicalLure: "Vinilo XL / Pellets", tip: "Pozas profundas de grandes ríos y embalses; equipo pesado obligado."),
        FishSpecies(id: 21, name: "Perca Fluviatilis", scientificName: "Perca fluviatilis", environment: .freshwater, rarity: .uncommon, typicalLure: "Microvinilo / Drop Shot", tip: "Caza en grupo junto a pilares, piedras y cambios de profundidad."),
        FishSpecies(id: 22, name: "Boga", scientificName: "Pseudochondrostoma polylepis", environment: .freshwater, rarity: .common, typicalLure: "Asticot / Mosca pequeña", tip: "Cardúmenes en corrientes suaves y tablas de río."),
        FishSpecies(id: 23, name: "Alburno", scientificName: "Alburnus alburnus", environment: .freshwater, rarity: .common, typicalLure: "Microseñuelo / Flotador", tip: "Superficie y capas altas; pez pasto clave para localizar depredadores."),
        FishSpecies(id: 24, name: "Tenca", scientificName: "Tinca tinca", environment: .freshwater, rarity: .uncommon, typicalLure: "Lombriz / Maíz", tip: "Charcas y aguas calmadas con abundante vegetación acuática.")
    ]

    static func species(byId id: Int) -> FishSpecies? {
        all.first { $0.id == id }
    }

    static func match(name query: String) -> FishSpecies? {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else { return nil }

        if let exact = all.first(where: { normalize($0.name) == normalizedQuery || normalize($0.scientificName) == normalizedQuery }) {
            return exact
        }
        return all.first(where: {
            let n = normalize($0.name)
            return normalizedQuery.contains(n) || n.contains(normalizedQuery)
        })
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "es_ES"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
