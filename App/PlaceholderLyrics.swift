import Foundation

/// Stand-in lines for phase 1. Each starts with the time it belongs to, so a late line is easy to spot.
enum PlaceholderLyrics {
    private static let secondsPerLine = 4
    private static let words = ["Test lyric line", "테스트 가사 줄", "テスト歌詞の行"]

    static func lines(at position: TimeInterval) -> (current: String, next: String) {
        let index = max(0, Int(position)) / secondsPerLine
        return (line(index), line(index + 1))
    }

    private static func line(_ index: Int) -> String {
        let time = Duration.seconds(index * secondsPerLine).formatted(.time(pattern: .minuteSecond))
        return "\(time) \(words[index % words.count])"
    }
}
