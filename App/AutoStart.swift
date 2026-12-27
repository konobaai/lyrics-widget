import Foundation

/// Decides when the Live Activity may start and end without a tap.
nonisolated struct AutoStart {
    /// A Live Activity that started by itself also ends by itself after ten minutes without music.
    static let quietLimit: TimeInterval = 600

    /// False from any start or stop until the music pauses, so a tap on Stop isn't undone right away.
    private var isArmed = true
    /// Set when nobody tapped Start. Holds the last time music was playing.
    private var lastHeard: Date?

    mutating func started(byItself: Bool, at now: Date = .now) {
        isArmed = false
        lastHeard = byItself ? now : nil
    }

    mutating func stopped() {
        isArmed = false
        lastHeard = nil
    }

    mutating func shouldStart(isPlaying: Bool) -> Bool {
        if !isPlaying { isArmed = true }
        return isPlaying && isArmed
    }

    mutating func shouldEnd(isPlaying: Bool, at now: Date = .now) -> Bool {
        guard let heard = lastHeard else { return false }
        if isPlaying { lastHeard = now }
        return !isPlaying && now.timeIntervalSince(heard) > Self.quietLimit
    }
}
