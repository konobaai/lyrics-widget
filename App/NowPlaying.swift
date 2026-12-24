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
    // The simulator has no Music app, so act out one song after another, each with a skip halfway.
    private static let launch = Date.now
    private static let songs = [
        ("アイドル", "YOASOBI", 213.0), ("Ditto", "NewJeans", 186.0), ("Shape of You", "Ed Sheeran", 234.0),
    ]

    static func requestAccess() async -> Bool { true }

    static func song() -> Song? {
        let elapsed = Date.now.timeIntervalSince(launch)
        let (title, artist, duration) = songs[Int(elapsed / 40) % songs.count]
        let played = elapsed.truncatingRemainder(dividingBy: 40)
        return Song(title: title, artist: artist, album: "", duration: duration,
                    position: 20 + played + (played > 20 ? 60 : 0), isPlaying: true)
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
