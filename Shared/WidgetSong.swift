import Foundation

/// Everything a widget needs to follow one song by itself. The app writes it, the widgets read it.
nonisolated struct WidgetSong: Codable {
    var state: LyricsAttributes.ContentState
    /// nil when there are none. The widget then shows the message in state.line.
    var lyrics: Lyrics?

    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.konobaai.lyricswidget")?
            .appending(path: "song.json")
    }

    static func load() -> WidgetSong? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(WidgetSong.self, from: data)
    }

    func save() {
        guard let file = Self.file else { return }
        // Widgets also update on the Lock Screen, so the file has to be readable there.
        try? JSONEncoder().encode(self).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func position(at date: Date) -> TimeInterval { (state.pausedAt ?? date).timeIntervalSince(state.songStart) }

    /// True once the song is over and the app hasn't sent another one.
    func isOver(at date: Date) -> Bool { state.pausedAt == nil && date >= state.songEnd }

    func lines(_ count: Int, at date: Date) -> [RollingLines.Line] {
        lyrics?.upcoming(count, at: position(at: date) + Lyrics.lead) ?? [.init(id: -1, text: state.line)]
    }

    /// Now, then every moment the widget has to redraw until the song ends.
    func changes(from now: Date) -> [Date] {
        guard state.pausedAt == nil, state.songEnd > now else { return [now] }
        // The extra 10 ms makes sure rounding never lands just before the line.
        let changes = (lyrics?.lines ?? []).map { state.songStart.addingTimeInterval($0.time - Lyrics.lead + 0.01) }
        return [now] + changes.filter { $0 > now && $0 < state.songEnd } + [state.songEnd]
    }

    /// Ignores what changes by itself as the song plays.
    func differs(from other: WidgetSong) -> Bool {
        let new = state, old = other.state
        let isPaused = new.pausedAt != nil
        let seeked = !isPaused && abs(new.songStart.timeIntervalSince(old.songStart)) > 1
        return seeked || isPaused != (old.pausedAt != nil) || lyrics != other.lyrics
            || new.title != old.title || new.artist != old.artist || new.theme != old.theme
            || (lyrics == nil && new.line != old.line)
            || (new.theme == .album && new.albumColor != old.albumColor)
    }
}

nonisolated extension Lyrics {
    /// The line at a position and the next ones with words.
    func upcoming(_ count: Int, at position: TimeInterval) -> [RollingLines.Line] {
        let now = moment(at: position)
        let rest = lines.indices.dropFirst(now.index.map { $0 + 1 } ?? 0).filter { !lines[$0].text.isEmpty }
        return [.init(id: now.index ?? -1, text: now.current)]
            + rest.prefix(count - 1).map { .init(id: $0, text: lines[$0].text) }
    }
}
