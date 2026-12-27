import CryptoKit
import Foundation

/// Holds the lyrics for the current song and remembers them on the device.
@Observable
final class LyricsLibrary {
    enum State: Equatable { case loading, ready(Lyrics), instrumental, missing, failed }

    private(set) var state = State.loading

    @ObservationIgnored private var current: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var retryAt: Date?
    private let service = LyricsService()

    /// Call as often as you like. It does nothing until the song changes or a failed search is due again.
    func follow(_ song: Song) {
        let isRetry = retryAt.map { $0 <= .now } ?? false
        guard song.key != current || isRetry else { return }
        current = song.key
        retryAt = nil
        task?.cancel()
        if let saved = load(song) {
            state = Self.state(for: saved)
            return
        }
        state = .loading
        task = Task { await find(song) }
    }

    private func find(_ song: Song) async {
        do {
            // Skipping through songs quickly shouldn't search for each one.
            try await Task.sleep(for: .milliseconds(400))
            let match = try await service.best(for: song)
            guard !Task.isCancelled, song.key == current else { return }
            if let match { save(match, for: song) }
            state = match.map(Self.state) ?? .missing
        } catch {
            guard !Task.isCancelled, song.key == current else { return }
            state = .failed
            retryAt = .now.addingTimeInterval((error as? LyricsService.Busy)?.retryAfter ?? 30)
        }
    }

    /// Every different synced version of the song, closest length first.
    func options(for song: Song) async throws -> [LyricsMatch] {
        var matches = try await service.search(title: song.title, artist: song.artist)
        if matches.isEmpty {
            matches = try await service.search(title: LyricsService.simplified(song.title), artist: nil)
        }
        var seen: Set<String> = []
        return matches.filter(\.isSynced).sorted { $0.lengthGap(to: song) < $1.lengthGap(to: song) }.filter {
            // Many entries are copies. Keep one of each wording, unless the timing differs by a second or more.
            let lines = Lyrics.parse($0.syncedLyrics ?? "")
            let start = lines.first.map { Int($0.time) } ?? 0
            return seen.insert("\(start)\n" + lines.map(\.text).joined(separator: "\n")).inserted
        }
    }

    /// Finds synced lyrics for any words someone types, best match first.
    func search(_ words: String) async throws -> [LyricsMatch] {
        try await service.search(words).filter(\.isSynced)
    }

    func choose(_ match: LyricsMatch, for song: Song) {
        save(match, for: song)
        guard song.key == current else { return }
        task?.cancel()
        retryAt = nil
        state = Self.state(for: match)
    }

    private static func state(for match: LyricsMatch) -> State {
        let lines = Lyrics.parse(match.syncedLyrics ?? "")
        guard !lines.isEmpty else { return match.instrumental == true ? .instrumental : .missing }
        return .ready(Lyrics(lines: lines, language: match.language))
    }

    // shortcut: saved lyrics are never cleared (about 5 KB a song), add a limit if it ever matters.
    private func file(for song: Song) -> URL {
        let name = SHA256.hash(data: Data(song.key.utf8)).map { String(format: "%02x", $0) }.joined()
        return .applicationSupportDirectory.appending(path: "Lyrics/\(name).json")
    }

    private func load(_ song: Song) -> LyricsMatch? {
        guard let data = try? Data(contentsOf: file(for: song)) else { return nil }
        return try? JSONDecoder().decode(LyricsMatch.self, from: data)
    }

    private func save(_ match: LyricsMatch, for song: Song) {
        let file = file(for: song)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(match).write(to: file, options: .atomic)
    }
}

extension Song: Identifiable {
    var id: String { key }
    var key: String { [title, artist, album, String(Int(duration.rounded()))].joined(separator: "\n") }
}
