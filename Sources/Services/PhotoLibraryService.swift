import Foundation
import Photos

enum PhotoLibraryError: LocalizedError {
    case permissionDenied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Sin permiso para guardar vídeos en Fotos. Actívalo en Ajustes > FishCam."
        case .saveFailed(let message):
            return "No se pudo guardar en Fotos: \(message)"
        }
    }
}

final class PhotoLibraryService {
    static func requestAuthorization() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .authorized, .limited:
            return true
        case .notDetermined:
            let newStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            return newStatus == .authorized || newStatus == .limited
        default:
            return false
        }
    }

    static func saveVideo(at fileURL: URL, toAlbum albumName: String) async throws {
        let authorized = await requestAuthorization()
        guard authorized else {
            throw PhotoLibraryError.permissionDenied
        }

        let trimmedAlbum = albumName.trimmingCharacters(in: .whitespacesAndNewlines)
        let album = trimmedAlbum.isEmpty ? nil : try await fetchOrCreateAlbum(named: trimmedAlbum)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                guard let assetRequest = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL),
                      let placeholder = assetRequest.placeholderForCreatedAsset else {
                    return
                }
                if let album,
                   let albumChangeRequest = PHAssetCollectionChangeRequest(for: album) {
                    albumChangeRequest.addAssets([placeholder] as NSArray)
                }
            }, completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: PhotoLibraryError.saveFailed(error.localizedDescription))
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoLibraryError.saveFailed("Error desconocido"))
                }
            })
        }
    }

    private static func fetchOrCreateAlbum(named name: String) async throws -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", name)
        if let existing = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options).firstObject {
            return existing
        }

        var localIdentifier: String?
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                let createRequest = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
                localIdentifier = createRequest.placeholderForCreatedAssetCollection.localIdentifier
            }, completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoLibraryError.saveFailed("No se pudo crear el álbum \(name)"))
                }
            })
        }

        guard let localIdentifier else { return nil }
        return PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [localIdentifier], options: nil).firstObject
    }
}
