import Foundation

nonisolated struct LyricLine: Equatable {
    let time: TimeInterval
    let text: String
}

nonisolated struct Lyrics: Equatable {
    let lines: [LyricLine]
    /// "ja" or "ko" when the lyrics are written in that language.
    let language: String?

    struct Moment: Equatable {
        /// nil before the first line.
        let index: Int?
        let current: String
        let next: String
        let nextIndex: Int?
        /// When the line changes, or nil on the last one.
        let changesAt: TimeInterval?
    }

    func moment(at position: TimeInterval) -> Moment {
        let index = lines.lastIndex { $0.time <= position }
        let rest = lines[(index.map { $0 + 1 } ?? 0)...]
        let nextIndex = rest.firstIndex { !$0.text.isEmpty }
        let text = index.map { lines[$0].text } ?? ""
        return Moment(index: index, current: text.isEmpty ? "♪" : text,
                      next: nextIndex.map { lines[$0].text } ?? "", nextIndex: nextIndex, changesAt: rest.first?.time)
    }

    /// Reads the LRC format: "[01:23.45] words", with optional repeated stamps and an offset tag.
    static func parse(_ source: String) -> [LyricLine] {
        // Lyrics come from the public. A Live Activity update fails above 4 KB, so cap each line.
        let longestLine = 200
        var offset = 0.0
        var lines: [LyricLine] = []
        for raw in source.split(whereSeparator: \.isNewline) {
            if let tag = raw.firstMatch(of: /\[offset:\s*([+-]?\d+)\]/), let milliseconds = Double(tag.1) {
                offset = milliseconds / 1000
            }
            var rest = raw.drop(while: \.isWhitespace)
            var times: [TimeInterval] = []
            while let stamp = rest.prefixMatch(of: /\[(\d{1,3}):(\d{1,2}(?:\.\d{1,3})?)\]\s*/),
                  let minutes = Double(stamp.1), let seconds = Double(stamp.2) {
                times.append(minutes * 60 + seconds)
                rest = rest[stamp.range.upperBound...]
            }
            let words = rest.replacing(/<\d{1,3}:\d{1,2}(?:\.\d{1,3})?>/, with: "")
                .trimmingCharacters(in: .whitespaces)
            lines += times.map { LyricLine(time: $0, text: String(words.prefix(longestLine))) }
        }
        return lines.map { LyricLine(time: max(0, $0.time - offset), text: $0.text) }.sorted { $0.time < $1.time }
    }
}

/// One entry in the LRCLIB database.
nonisolated struct LyricsMatch: Codable, Equatable, Identifiable {
    let id: Int
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: Double?
    let instrumental: Bool?
    let syncedLyrics: String?

    var isSynced: Bool { syncedLyrics?.isEmpty == false }
    var language: String? { Self.language(of: syncedLyrics ?? "") }

    /// Some entries follow every line with a romanized or translated copy at the same time.
    var hasDoubledLines: Bool {
        let times = Lyrics.parse(syncedLyrics ?? "").map(\.time)
        return Set(times).count * 4 < times.count * 3
    }

    /// Songs often mix in English, so a tenth of the letters is enough to call it Japanese or Korean.
    static func language(of text: String) -> String? {
        var korean = 0, japanese = 0, total = 0
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            total += 1
            switch scalar.value {
            case 0xAC00...0xD7A3: korean += 1
            case 0x3040...0x30FF: japanese += 1
            default: break
            }
        }
        guard max(korean, japanese) * 10 > total else { return nil }
        return korean >= japanese ? "ko" : "ja"
    }
}

nonisolated extension [LyricsMatch] {
    /// The entry that fits the song best, preferring lyrics in the song's own script over romanized ones.
    func best(for song: Song) -> LyricsMatch? {
        let usable = filter { $0.isSynced && $0.lengthGap(to: song) <= 3 }
        let native = usable.filter { $0.language != nil }
        // A lone Japanese or Korean entry among many English ones is a translation, not the original.
        guard native.count * 5 >= usable.count, !native.isEmpty else {
            return usable.filter { $0.language == nil }.closest(to: song)
        }
        let language = song.languageHint
            ?? native.first { $0.isSameAlbum(as: song) }?.language
            ?? (native.count { $0.language == "ja" } * 2 > native.count ? "ja" : "ko")
        let wanted = native.filter { $0.language == language }
        return (wanted.isEmpty ? native : wanted).closest(to: song)
    }

    private func closest(to song: Song) -> LyricsMatch? {
        let clean = filter { !$0.hasDoubledLines }
        return (clean.isEmpty ? self : clean).min { a, b in
            let sameAlbum = (a.isSameAlbum(as: song), b.isSameAlbum(as: song))
            return sameAlbum.0 == sameAlbum.1 ? a.lengthGap(to: song) < b.lengthGap(to: song) : sameAlbum.0
        }
    }
}

nonisolated extension LyricsMatch {
    /// Zero when the song's length isn't known yet.
    func lengthGap(to song: Song) -> TimeInterval {
        guard song.duration > 0 else { return 0 }
        return duration.map { abs($0 - song.duration) } ?? .infinity
    }

    func isSameAlbum(as song: Song) -> Bool {
        !song.album.isEmpty && albumName?.localizedCaseInsensitiveCompare(song.album) == .orderedSame
    }
}

nonisolated extension Song {
    /// K-pop songs often share a title with their Japanese version, so read the label or the script.
    var languageHint: String? {
        let text = "\(title) \(album)"
        if text.localizedCaseInsensitiveContains("japanese ver") { return "ja" }
        if text.localizedCaseInsensitiveContains("korean ver") { return "ko" }
        return LyricsMatch.language(of: title) ?? LyricsMatch.language(of: album)
    }
}
