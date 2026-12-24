import Foundation

nonisolated struct LyricLine: Codable, Equatable {
    let time: TimeInterval
    let text: String
}

nonisolated struct Lyrics: Codable, Equatable {
    /// Start each change this early, so the line has arrived by the time it is sung.
    static let lead: TimeInterval = 0.3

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
