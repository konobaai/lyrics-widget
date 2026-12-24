import ActivityKit
import Foundation

nonisolated struct LyricsAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var line: String
        var nextLine: String
        /// Which lines of the song these are, so the next line can glide up into the current one.
        var lineIndex = -1
        var nextIndex: Int?
        /// "ja" or "ko", so shared characters are drawn the way that language writes them.
        var language: String?
        /// The moment the song was at 0:00, so the system can run the clock without updates from the app.
        var songStart: Date
        var songEnd: Date
        /// Where the song was when this update was sent.
        var position: TimeInterval
        /// Set while the music is paused.
        var pausedAt: Date?
        /// iOS has no way to hide the Dynamic Island, so turning it off leaves it empty instead.
        var showsInIsland = true
        var theme = Theme.liquidGlass
        /// The album cover's average color as 0xRRGGBB, when there is one.
        var albumColor: Int?
    }
}
