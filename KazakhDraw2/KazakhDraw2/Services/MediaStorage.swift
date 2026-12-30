import Foundation
import UIKit
import AVFoundation

/// Manages imported PNG sprites, background photos, and audio files inside the app's Documents folder.
public final class MediaStorage {
    public static let shared = MediaStorage()

    private let fm = FileManager.default
    private var imageCache: [String: UIImage] = [:]
    private let cacheLock = NSLock()

    public let imagesDirectory: URL
    public let audioDirectory: URL
    public let libraryDirectory: URL
    public let exportsDirectory: URL

    private init() {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let root = docs.appendingPathComponent("KazakhDraw2Data", isDirectory: true)
        imagesDirectory = root.appendingPathComponent("Images", isDirectory: true)
        audioDirectory = root.appendingPathComponent("Audio", isDirectory: true)
        libraryDirectory = root.appendingPathComponent("Library", isDirectory: true)
        exportsDirectory = root.appendingPathComponent("Exports", isDirectory: true)
        for dir in [imagesDirectory, audioDirectory, libraryDirectory, exportsDirectory] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    public func savePNG(image: UIImage, preferredName: String = "sprite") -> String? {
        guard let data = image.pngData() else { return nil }
        let safe = preferredName.replacingOccurrences(of: " ", with: "_")
        let name = "\(safe)_\(UUID().uuidString.prefix(8)).png"
        let url = imagesDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            cacheLock.lock()
            imageCache[name] = image
            cacheLock.unlock()
            return name
        } catch {
            return nil
        }
    }

    public func saveImageData(_ data: Data, fileExtension: String = "png") -> String? {
        guard let img = UIImage(data: data) else { return nil }
        if fileExtension.lowercased() == "png" {
            return savePNG(image: img, preferredName: "img")
        }
        let name = "bg_\(UUID().uuidString.prefix(8)).\(fileExtension)"
        let url = imagesDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            cacheLock.lock()
            imageCache[name] = img
            cacheLock.unlock()
            return name
        } catch {
            return nil
        }
    }

    public func loadImage(fileName: String?) -> UIImage? {
        guard let fileName = fileName, !fileName.isEmpty else { return nil }
        cacheLock.lock()
        if let cached = imageCache[fileName] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let url = imagesDirectory.appendingPathComponent(fileName)
        guard let img = UIImage(contentsOfFile: url.path) else { return nil }
        cacheLock.lock()
        imageCache[fileName] = img
        cacheLock.unlock()
        return img
    }

    public func importAudio(from sourceURL: URL) -> (fileName: String, title: String, duration: Double)? {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }

        let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
        let baseTitle = sourceURL.deletingPathExtension().lastPathComponent
        let fileName = "audio_\(UUID().uuidString.prefix(8)).\(ext)"
        let dest = audioDirectory.appendingPathComponent(fileName)
        do {
            try fm.copyItem(at: sourceURL, to: dest)
            let asset = AVAsset(url: dest)
            let duration = CMTimeGetSeconds(asset.duration)
            let validDuration = duration.isFinite && duration > 0 ? duration : 3.0
            return (fileName, baseTitle, validDuration)
        } catch {
            return nil
        }
    }

    public func audioURL(fileName: String) -> URL {
        audioDirectory.appendingPathComponent(fileName)
    }

    public func tempExportURL(fileName: String) -> URL {
        exportsDirectory.appendingPathComponent(fileName)
    }
}
