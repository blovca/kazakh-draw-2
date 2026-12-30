import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

public enum ExportFormat: String, CaseIterable, Identifiable {
    case mp4 = "MP4 (Видео)"
    case gif = "GIF (Анимация)"
    case pngSequence = "PNG (Серия кадров)"

    public var id: String { rawValue }
}

public enum ExportError: LocalizedError {
    case failedToCreateWriter
    case failedToCreatePixelBuffer
    case failedToCreateGIF
    case photoLibraryDenied
    case emptyProject

    public var errorDescription: String? {
        switch self {
        case .failedToCreateWriter: return "Не удалось создать видео-файл MP4."
        case .failedToCreatePixelBuffer: return "Ошибка создания буфера кадра."
        case .failedToCreateGIF: return "Не удалось сохранить GIF-анимацию."
        case .photoLibraryDenied: return "Нет доступа к приложению «Фото». Разрешите доступ в настройках iOS."
        case .emptyProject: return "В проекте нет кадров для экспорта."
        }
    }
}

/// Renders full projects with tweening, camera shake, and audio tracks to MP4, GIF, or PNG sequence.
public final class ExportManager {
    public static let shared = ExportManager()

    private init() {}

    /// Builds flattened list of frames respecting tween steps.
    private func expandFrames(project: CartoonProject) -> [(frame: AnimationFrame, time: Double)] {
        guard !project.frames.isEmpty else { return [] }
        let steps = project.tweenEnabled ? max(1, project.tweenSteps) : 1
        let keyInterval = 1.0 / Double(max(1, project.fps))
        var result: [(AnimationFrame, Double)] = []
        var elapsed: Double = 0

        for i in 0..<project.frames.count {
            if i == project.frames.count - 1 {
                result.append((project.frames[i], elapsed))
            } else {
                for s in 0..<steps {
                    let t = Double(s) / Double(steps)
                    let sampled = AnimationEngine.sampleFrame(project: project, keyIndex: i, t: t)
                    result.append((sampled, elapsed))
                    elapsed += keyInterval / Double(steps)
                }
            }
        }
        return result
    }

    // MARK: - MP4 Export (AVAssetWriter + optional audio mix)

    public func exportMP4(
        project: CartoonProject,
        scale: Double = 1.0,
        progress: @escaping (Double) -> Void
    ) async throws -> URL {
        let frames = expandFrames(project: project)
        guard !frames.isEmpty else { throw ExportError.emptyProject }

        let width = Int((project.canvasWidth * scale).rounded() / 2) * 2
        let height = Int((project.canvasHeight * scale).rounded() / 2) * 2
        let size = CGSize(width: max(64, width), height: max(64, height))

        let videoOnlyURL = MediaStorage.shared.tempExportURL(fileName: "video_\(UUID().uuidString.prefix(8)).mp4")
        try? FileManager.default.removeItem(at: videoOnlyURL)

        guard let writer = try? AVAssetWriter(outputURL: videoOnlyURL, fileType: .mp4) else {
            throw ExportError.failedToCreateWriter
        }

        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: width * height * 6,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false

        let pixelAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: pixelAttrs)
        guard writer.canAdd(input) else { throw ExportError.failedToCreateWriter }
        writer.add(input)

        let effectiveFPS = max(1, project.fps * (project.tweenEnabled ? max(1, project.tweenSteps) : 1))
        let frameDuration = CMTime(value: 1, timescale: CMTimeScale(effectiveFPS))

        guard writer.startWriting() else { throw ExportError.failedToCreateWriter }
        writer.startSession(atSourceTime: .zero)

        let renderOpts: FrameRenderer.RenderOptions = {
            var o = FrameRenderer.RenderOptions()
            o.showFrameBounds = false
            o.showGrid = false
            o.showGuides = false
            o.showPivots = false
            o.showOnionSkin = false
            o.applyCameraShake = true
            return o
        }()

        for (idx, item) in frames.enumerated() {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            var opts = renderOpts
            opts.timeSeconds = item.time

            guard let buffer = makePixelBuffer(from: project, frame: item.frame, size: size, options: opts, pool: adaptor.pixelBufferPool) else {
                throw ExportError.failedToCreatePixelBuffer
            }
            let pts = CMTimeMultiply(frameDuration, multiplier: Int32(idx))
            adaptor.append(buffer, withPresentationTime: pts)

            await MainActor.run {
                progress(Double(idx + 1) / Double(frames.count) * 0.85)
            }
        }

        input.markAsFinished()
        await writer.finishWriting()

        // Mux audio clips if present
        let activeClips = project.audioClips.filter { !$0.isMuted }
        if !activeClips.isEmpty {
            let finalURL = try await muxAudio(videoURL: videoOnlyURL, project: project, clips: activeClips)
            await MainActor.run { progress(1.0) }
            return finalURL
        }

        await MainActor.run { progress(1.0) }
        return videoOnlyURL
    }

    private func makePixelBuffer(
        from project: CartoonProject,
        frame: AnimationFrame,
        size: CGSize,
        options: FrameRenderer.RenderOptions,
        pool: CVPixelBufferPool?
    ) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        if let pool = pool {
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        } else {
            CVPixelBufferCreate(nil, Int(size.width), Int(size.height), kCVPixelFormatType_32ARGB, nil, &buffer)
        }
        guard let pb = buffer else { return nil }

        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }

        guard let base = CVPixelBufferGetBaseAddress(pb),
              let ctx = CGContext(
                data: base,
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
              ) else {
            return nil
        }

        // Flip UIKit-style top-left origin so FrameRenderer matches live canvas identically
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
        FrameRenderer.draw(in: ctx, viewSize: size, project: project, frame: frame, options: options)
        return pb
    }

    private func muxAudio(videoURL: URL, project: CartoonProject, clips: [AudioClip]) async throws -> URL {
        let composition = AVMutableComposition()
        let videoAsset = AVURLAsset(url: videoURL)
        guard let videoTrack = try await videoAsset.loadTracks(withMediaType: .video).first,
              let compVideo = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            return videoURL
        }
        let duration = try await videoAsset.load(.duration)
        try compVideo.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: videoTrack, at: .zero)

        let audioMix = AVMutableAudioMix()
        var params: [AVMutableAudioMixInputParameters] = []

        for clip in clips {
            let url = MediaStorage.shared.audioURL(fileName: clip.fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let asset = AVURLAsset(url: url)
            guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
                  let compAudio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                continue
            }
            let assetDuration = (try? await asset.load(.duration)) ?? .zero
            let startSec = Double(clip.startFrame) / Double(max(1, project.fps))
            let startTime = CMTime(seconds: startSec, preferredTimescale: 600)
            let trimStart = CMTime(seconds: clip.trimStartSeconds, preferredTimescale: 600)
            let maxPlayable = CMTimeSubtract(duration, startTime)
            if CMTimeCompare(maxPlayable, .zero) <= 0 { continue }
            let clipRangeDur = min(CMTimeSubtract(assetDuration, trimStart), maxPlayable)
            if CMTimeCompare(clipRangeDur, .zero) <= 0 { continue }

            try? compAudio.insertTimeRange(CMTimeRange(start: trimStart, duration: clipRangeDur), of: track, at: startTime)
            let p = AVMutableAudioMixInputParameters(track: compAudio)
            p.setVolume(Float(max(0, min(1, clip.volume))), at: .zero)
            params.append(p)
        }
        audioMix.inputParameters = params

        let outputURL = MediaStorage.shared.tempExportURL(fileName: "KazakhDraw2_\(UUID().uuidString.prefix(8)).mp4")
        try? FileManager.default.removeItem(at: outputURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            return videoURL
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.audioMix = audioMix
        await exporter.export()
        return exporter.status == .completed ? outputURL : videoURL
    }

    // MARK: - GIF Export

    public func exportGIF(
        project: CartoonProject,
        maxWidth: Double = 640,
        progress: @escaping (Double) -> Void
    ) async throws -> URL {
        let frames = expandFrames(project: project)
        guard !frames.isEmpty else { throw ExportError.emptyProject }

        let aspect = project.canvasHeight / max(1, project.canvasWidth)
        let size = CGSize(width: maxWidth, height: (maxWidth * aspect).rounded())
        let outURL = MediaStorage.shared.tempExportURL(fileName: "KazakhDraw2_\(UUID().uuidString.prefix(8)).gif")
        try? FileManager.default.removeItem(at: outURL)

        guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else {
            throw ExportError.failedToCreateGIF
        }

        let gifProps: [String: Any] = [kCGImagePropertyGIFDictionary as String: [kCGImagePropertyGIFLoopCount as String: 0]]
        CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

        let effectiveFPS = max(1, project.fps * (project.tweenEnabled ? max(1, project.tweenSteps) : 1))
        let delay = 1.0 / Double(effectiveFPS)
        let frameProps: [String: Any] = [kCGImagePropertyGIFDictionary as String: [kCGImagePropertyGIFDelayTime as String: delay]]

        var opts = FrameRenderer.RenderOptions()
        opts.showFrameBounds = false
        opts.applyCameraShake = true

        for (idx, item) in frames.enumerated() {
            opts.timeSeconds = item.time
            let img = FrameRenderer.renderToImage(project: project, frame: item.frame, size: size, options: opts)
            if let cg = img.cgImage {
                CGImageDestinationAddImage(dest, cg, frameProps as CFDictionary)
            }
            await MainActor.run {
                progress(Double(idx + 1) / Double(frames.count))
            }
        }

        guard CGImageDestinationFinalize(dest) else { throw ExportError.failedToCreateGIF }
        return outURL
    }

    // MARK: - PNG Sequence Export

    public func exportPNGSequence(
        project: CartoonProject,
        progress: @escaping (Double) -> Void
    ) async throws -> [URL] {
        let frames = expandFrames(project: project)
        guard !frames.isEmpty else { throw ExportError.emptyProject }

        let size = CGSize(width: project.canvasWidth, height: project.canvasHeight)
        let folder = MediaStorage.shared.tempExportURL(fileName: "PNG_\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var urls: [URL] = []
        var opts = FrameRenderer.RenderOptions()
        opts.showFrameBounds = false
        opts.applyCameraShake = true

        for (idx, item) in frames.enumerated() {
            opts.timeSeconds = item.time
            let img = FrameRenderer.renderToImage(project: project, frame: item.frame, size: size, options: opts)
            let url = folder.appendingPathComponent(String(format: "frame_%04d.png", idx + 1))
            if let data = img.pngData() {
                try data.write(to: url)
                urls.append(url)
            }
            await MainActor.run {
                progress(Double(idx + 1) / Double(frames.count))
            }
        }
        return urls
    }

    // MARK: - Save to Photos

    public func saveVideoToPhotos(url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw ExportError.photoLibraryDenied }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }

    public func saveImageToPhotos(url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw ExportError.photoLibraryDenied }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
        }
    }
}
