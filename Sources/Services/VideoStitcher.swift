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
    /// Stitches ordered pre-buffer chunks and the active recording chunk into a single seamless video.
    /// Uses passthrough export first for instant, lossless concatenation, falling back to high-quality re-encode if needed.
    static func stitch(
        preBufferURLs: [URL],
        mainRecordingURL: URL,
        targetPreBufferSeconds: Double
    ) async throws -> URL {
        let validPreBuffer = preBufferURLs.filter { FileManager.default.fileExists(atPath: $0.path) }
        let allURLs = validPreBuffer + (FileManager.default.fileExists(atPath: mainRecordingURL.path) ? [mainRecordingURL] : [])

        guard !allURLs.isEmpty else {
            throw VideoStitcherError.noInputFiles
        }

        // Fast path: single file (e.g. pre-buffer set to 0s)
        if allURLs.count == 1 {
            return allURLs[0]
        }

        // Load durations of pre-buffer chunks to trim excess seconds from the oldest chunk
        var preBufferAssets: [(url: URL, asset: AVURLAsset, duration: CMTime)] = []
        var totalPreBufferDuration: Double = 0

        for url in validPreBuffer {
            let asset = AVURLAsset(url: url)
            if let duration = try? await asset.load(.duration), duration.seconds.isFinite, duration.seconds > 0.05 {
                preBufferAssets.append((url, asset, duration))
                totalPreBufferDuration += duration.seconds
            }
        }

        // Drop oldest whole chunks that are completely beyond targetPreBufferSeconds
        while preBufferAssets.count > 1,
              let first = preBufferAssets.first,
              (totalPreBufferDuration - first.duration.seconds) >= targetPreBufferSeconds {
            totalPreBufferDuration -= first.duration.seconds
            preBufferAssets.removeFirst()
        }

        let mainAsset = AVURLAsset(url: mainRecordingURL)
        let mainDuration = (try? await mainAsset.load(.duration)) ?? .zero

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

        // Helper to append a slice of an asset
        func append(asset: AVURLAsset, startOffset: Double, duration: CMTime) async {
            guard duration.seconds.isFinite, duration.seconds > 0.05 else { return }
            let startCM = CMTime(seconds: max(0, startOffset), preferredTimescale: 600)
            let clampedDuration = CMTimeSubtract(duration, startCM)
            guard clampedDuration.seconds > 0.05 else { return }

            let range = CMTimeRange(start: startCM, duration: clampedDuration)

            if let videoTracks = try? await asset.loadTracks(withMediaType: .video),
               let videoTrack = videoTracks.first {
                if !appliedTransform {
                    if let transform = try? await videoTrack.load(.preferredTransform) {
                        compVideoTrack.preferredTransform = transform
                        appliedTransform = true
                    }
                }
                try? compVideoTrack.insertTimeRange(range, of: videoTrack, at: currentTime)
            }

            if let compAudioTrack,
               let audioTracks = try? await asset.loadTracks(withMediaType: .audio),
               let audioTrack = audioTracks.first {
                try? compAudioTrack.insertTimeRange(range, of: audioTrack, at: currentTime)
            }

            currentTime = CMTimeAdd(currentTime, clampedDuration)
        }

        // Trim the very first pre-buffer chunk if total pre-buffer exceeds target
        let excessSeconds = max(0, totalPreBufferDuration - targetPreBufferSeconds)
        for (index, item) in preBufferAssets.enumerated() {
            let trimStart = (index == 0 && excessSeconds > 0.3 && excessSeconds < item.duration.seconds - 0.3) ? excessSeconds : 0
            await append(asset: item.asset, startOffset: trimStart, duration: item.duration)
        }

        if mainDuration.seconds.isFinite, mainDuration.seconds > 0.05 {
            await append(asset: mainAsset, startOffset: 0, duration: mainDuration)
        }

        // Remove empty audio track if no audio was inserted
        if let compAudioTrack, compAudioTrack.segments.isEmpty {
            composition.removeTrack(compAudioTrack)
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("FishCam_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6)).mov")

        // Try instantaneous lossless passthrough first
        do {
            try await export(composition: composition, to: outputURL, preset: AVAssetExportPresetPassthrough, fileType: .mov)
            return outputURL
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            // Fallback to highest-quality re-encode if container tracks slightly differed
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
