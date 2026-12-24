import Foundation
import MediaPlayer

nonisolated struct Song: Equatable {
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let position: TimeInterval
    let isPlaying: Bool
}

/// Reads whatever the Music app is playing. Never controls playback.
enum NowPlaying {
    #if targetEnvironment(simulator)
    // The simulator has no Music app, so pretend a four-minute song loops from launch.
    private static let launch = Date.now

    static func requestAccess() async -> Bool { true }

    static func song() -> Song? {
        let elapsed = Date.now.timeIntervalSince(launch)
        return Song(title: "Sample Song", artist: "Simulator", album: "", duration: 240,
                    position: elapsed.truncatingRemainder(dividingBy: 240), isPlaying: true)
    }
    #else
    static func requestAccess() async -> Bool {
        guard await MPMediaLibrary.requestAuthorization() == .authorized else { return false }
        // Keeps the song and position current while Music is controlled from outside this app.
        MPMusicPlayerController.systemMusicPlayer.beginGeneratingPlaybackNotifications()
        return true
    }

    static func song() -> Song? {
        let player = MPMusicPlayerController.systemMusicPlayer
        guard let item = player.nowPlayingItem else { return nil }
        // currentPlaybackTime is NaN while a streamed song is still loading.
        let position = player.currentPlaybackTime
        return Song(title: item.title ?? "Unknown song", artist: item.artist ?? "", album: item.albumTitle ?? "",
                    duration: item.playbackDuration, position: position.isFinite ? position : 0,
                    isPlaying: player.playbackState == .playing)
    }
    #endif
}
