import Foundation
import Photos
import AVFoundation
import UIKit
import Combine

struct DashcamClipItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    let creationDate: Date
    let duration: TimeInterval

    var formattedDuration: String {
        let total = Int(round(duration))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

final class ClipLibraryService: ObservableObject {
    @Published private(set) var clips: [DashcamClipItem] = []
    @Published private(set) var isLoading: Bool = false

    private let imageManager = PHCachingImageManager()

    func refresh(albumName: String) {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            DispatchQueue.main.async {
                self.clips = []
            }
            return
        }

        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "title = %@", albumName.isEmpty ? "FishCam" : albumName)

            var items: [DashcamClipItem] = []
            if let album = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options).firstObject {
                let assetOptions = PHFetchOptions()
                assetOptions.predicate = NSPredicate(format: "mediaType = %d", PHAssetMediaType.video.rawValue)
                assetOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

                let result = PHAsset.fetchAssets(in: album, options: assetOptions)
                result.enumerateObjects { asset, _, _ in
                    items.append(
                        DashcamClipItem(
                            id: asset.localIdentifier,
                            asset: asset,
                            creationDate: asset.creationDate ?? Date(),
                            duration: asset.duration
                        )
                    )
                }
            }

            DispatchQueue.main.async {
                self?.clips = items
                self?.isLoading = false
            }
        }
    }

    func loadThumbnail(for asset: PHAsset, targetSize: CGSize = CGSize(width: 240, height: 240), completion: @escaping (UIImage?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true

        imageManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    func loadPlayerItem(for asset: PHAsset, completion: @escaping (AVPlayerItem?) -> Void) {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic

        imageManager.requestPlayerItem(forVideo: asset, options: options) { item, _ in
            DispatchQueue.main.async {
                completion(item)
            }
        }
    }
}
