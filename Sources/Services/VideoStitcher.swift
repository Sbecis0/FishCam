import Foundation
import AVFoundation

enum VideoStitcherError: LocalizedError {
    case noInputFiles
    case failedToCreateExportSession
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .noInputFiles:
            return "No hay segmentos de vídeo para guardar."
        case .failedToCreateExportSession:
            return "No se pudo preparar la exportación del vídeo."
        case .exportFailed(let reason):
            return "Error al exportar vídeo: \(reason)"
        }
    }
}

final class VideoStitcher {
    /// Stitches ordered whole pre-buffer chunks (starting cleanly on IDR keyframes, never mid-GOP)
    /// and the active recording chunk into a single seamless video without micro-cuts or frame jumps.
    static func stitch(
        preBufferURLs: [URL],
        mainRecordingURL: URL,
        targetPreBufferSeconds: Double
    ) async throws -> URL {
        // Guarantee strict chronological sequence order
        let validPreBuffer = preBufferURLs
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        let hasMain = FileManager.default.fileExists(atPath: mainRecordingURL.path)
        let allURLs = validPreBuffer + (hasMain ? [mainRecordingURL] : [])

        guard !allURLs.isEmpty else {
            throw VideoStitcherError.noInputFiles
        }

        // Fast path: single file (e.g. pre-buffer set to 0s)
        if allURLs.count == 1 {
            return allURLs[0]
        }

        // Keep only whole pre-buffer chunks needed to cover targetPreBufferSeconds (avoid mid-GOP trims!)
        var preBufferAssets: [(asset: AVURLAsset, duration: Double)] = []
        var totalPreBufferDuration: Double = 0

        for url in validPreBuffer {
            let asset = AVURLAsset(url: url)
            if let videoTrack = try? await asset.loadTracks(withMediaType: .video).first,
               let timeRange = try? await videoTrack.load(.timeRange),
               timeRange.duration.seconds.isFinite,
               timeRange.duration.seconds > 0.1 {
                preBufferAssets.append((asset, timeRange.duration.seconds))
                totalPreBufferDuration += timeRange.duration.seconds
            }
        }

        while preBufferAssets.count > 1,
              let first = preBufferAssets.first,
              (totalPreBufferDuration - first.duration) >= targetPreBufferSeconds {
            totalPreBufferDuration -= first.duration
            preBufferAssets.removeFirst()
        }

        var orderedAssets = preBufferAssets.map { $0.asset }
        if hasMain {
            orderedAssets.append(AVURLAsset(url: mainRecordingURL))
        }

        let composition = AVMutableComposition()
        guard let compVideoTrack = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw VideoStitcherError.failedToCreateExportSession
        }
        let compAudioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        )

        var currentTime = CMTime.zero
        var appliedTransform = false

        for asset in orderedAssets {
            guard let videoTracks = try? await asset.loadTracks(withMediaType: .video),
                  let videoTrack = videoTracks.first,
                  let videoRange = try? await videoTrack.load(.timeRange),
                  videoRange.duration.seconds.isFinite,
                  videoRange.duration.seconds > 0.05 else {
                continue
            }

            if !appliedTransform, let transform = try? await videoTrack.load(.preferredTransform) {
                compVideoTrack.preferredTransform = transform
                appliedTransform = true
            }

            // Use the exact video track timeRange so video & audio stay locked frame-for-frame at every seam
            try? compVideoTrack.insertTimeRange(videoRange, of: videoTrack, at: currentTime)

            if let compAudioTrack,
               let audioTracks = try? await asset.loadTracks(withMediaType: .audio),
               let audioTrack = audioTracks.first,
               let audioRange = try? await audioTrack.load(.timeRange),
               audioRange.duration.seconds.isFinite,
               audioRange.duration.seconds > 0.05 {
                let clampedDuration = CMTimeMinimum(videoRange.duration, audioRange.duration)
                let syncedAudioRange = CMTimeRange(start: audioRange.start, duration: clampedDuration)
                try? compAudioTrack.insertTimeRange(syncedAudioRange, of: audioTrack, at: currentTime)
            }

            currentTime = CMTimeAdd(currentTime, videoRange.duration)
        }

        if let compAudioTrack, compAudioTrack.segments.isEmpty {
            composition.removeTrack(compAudioTrack)
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("FishCam_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6)).mov")

        do {
            try await export(composition: composition, to: outputURL, preset: AVAssetExportPresetPassthrough, fileType: .mov)
            return outputURL
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            let fallbackURL = outputURL.deletingPathExtension().appendingPathExtension("mp4")
            try await export(composition: composition, to: fallbackURL, preset: AVAssetExportPresetHighestQuality, fileType: .mp4)
            return fallbackURL
        }
    }

    private static func export(
        composition: AVMutableComposition,
        to outputURL: URL,
        preset: String,
        fileType: AVFileType
    ) async throws {
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try? FileManager.default.removeItem(at: outputURL)
        }

        guard let exporter = AVAssetExportSession(asset: composition, presetName: preset) else {
            throw VideoStitcherError.failedToCreateExportSession
        }

        exporter.outputURL = outputURL
        exporter.outputFileType = fileType
        exporter.shouldOptimizeForNetworkUse = false

        await withCheckedContinuation { continuation in
            exporter.exportAsynchronously {
                continuation.resume()
            }
        }

        switch exporter.status {
        case .completed:
            return
        case .failed:
            throw VideoStitcherError.exportFailed(exporter.error?.localizedDescription ?? "Desconocido")
        case .cancelled:
            throw VideoStitcherError.exportFailed("Exportación cancelada")
        default:
            throw VideoStitcherError.exportFailed("Estado inesperado (\(exporter.status.rawValue))")
        }
    }
}
