import Foundation
import AVFoundation

/// Synchronizes MP3/M4A/WAV audio clips with timeline frames during live playback.
public final class AudioManager {
    public static let shared = AudioManager()

    private var players: [UUID: AVAudioPlayer] = [:]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    public func stopAll() {
        for p in players.values {
            p.stop()
        }
        players.removeAll()
    }

    public func triggerClips(startingAtFrame frameIndex: Int, clips: [AudioClip]) {
        for clip in clips where !clip.isMuted && clip.startFrame == frameIndex {
            let url = MediaStorage.shared.audioURL(fileName: clip.fileName)
            guard FileManager.default.fileExists(atPath: url.path),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.volume = Float(max(0, min(1, clip.volume)))
            player.currentTime = max(0, clip.trimStartSeconds)
            player.prepareToPlay()
            player.play()
            players[clip.id] = player
        }
    }

    public func previewClip(_ clip: AudioClip) {
        stopAll()
        let url = MediaStorage.shared.audioURL(fileName: clip.fileName)
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = Float(max(0, min(1, clip.volume)))
        player.currentTime = max(0, clip.trimStartSeconds)
        player.play()
        players[clip.id] = player
    }
}
