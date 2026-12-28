import Foundation
import UIKit

struct FishIdentificationResult {
    let matchedSpecies: FishSpecies?
    let rawSpeciesName: String
    let scientificName: String
    let confidence: Int
    let note: String
}

enum FishIdentifierError: LocalizedError {
    case missingApiKey
    case invalidImage
    case networkError(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingApiKey:
            return "Añade tu clave gratuita de Gemini en Ajustes para identificar peces automáticamente, o elige la especie a mano abajo."
        case .invalidImage:
            return "No se pudo procesar la foto seleccionada."
        case .networkError(let msg):
            return "Sin conexión o error de IA: \(msg)"
        case .invalidResponse:
            return "No se pudo interpretar la respuesta de la IA. Elige la especie manualmente."
        }
    }
}

final class FishIdentifierService {
    /// Identifies a fish photo using Gemini Vision (gemini-2.5-flash) and matches it against FishCatalog.
    static func identify(image: UIImage, apiKey: String) async throws -> FishIdentificationResult {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw FishIdentifierError.missingApiKey
        }

        let resized = resizeForUpload(image: image, maxDimension: 1024)
        guard let jpegData = resized.jpegData(compressionQuality: 0.78) else {
            throw FishIdentifierError.invalidImage
        }
        let base64 = jpegData.base64EncodedString()

        let catalogList = FishCatalog.all.map { $0.name }.joined(separator: ", ")
        let prompt = """
        Identifica el pez de esta foto de pesca deportiva en España.
        Responde SOLO con un objeto JSON válido (sin markdown ni texto extra) con estas claves exactas:
        {
          "speciesName": "nombre común en español (usa exactamente uno de esta lista si coincide: \(catalogList))",
          "scientificName": "nombre científico",
          "confidence": 0-100,
          "note": "breve descripción de 1 frase en español sobre esta especie"
        }
        """

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(trimmedKey)") else {
            throw FishIdentifierError.invalidResponse
        }

        let payload: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt],
                        [
                            "inline_data": [
                                "mime_type": "image/jpeg",
                                "data": base64
                            ]
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.2,
                "responseMimeType": "application/json"
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 20
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw FishIdentifierError.networkError(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw FishIdentifierError.networkError("Código HTTP \(http.statusCode). Revisa tu clave de Gemini en Ajustes.")
        }

        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String else {
            throw FishIdentifierError.invalidResponse
        }

        let cleanedJSON = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = cleanedJSON.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let speciesName = parsed["speciesName"] as? String else {
            throw FishIdentifierError.invalidResponse
        }

        let sciName = parsed["scientificName"] as? String ?? ""
        let confidence = parsed["confidence"] as? Int ?? 85
        let note = parsed["note"] as? String ?? ""
        let matched = FishCatalog.match(name: speciesName) ?? FishCatalog.match(name: sciName)

        return FishIdentificationResult(
            matchedSpecies: matched,
            rawSpeciesName: speciesName,
            scientificName: sciName,
            confidence: confidence,
            note: note
        )
    }

    private static func resizeForUpload(image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }

        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
