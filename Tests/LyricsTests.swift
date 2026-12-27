import Foundation
import Testing
@testable import LyricsWidget

// All lines here are made up. Never add real lyrics to this file.
struct ParsingTests {
    @Test func readsStampsInOrder() {
        let lines = Lyrics.parse("[ar:Someone]\r\n[01:02.50] second\r\n[00:01.00]first\n[00:05.00]\nno stamp")
        #expect(lines == [.init(time: 1, text: "first"), .init(time: 5, text: ""), .init(time: 62.5, text: "second")])
    }

    @Test func readsRepeatsOffsetAndWordStamps() {
        let lines = Lyrics.parse("[offset:+500]\n[00:10.00][00:20.00]<00:10.00>la <00:11.00>la")
        #expect(lines == [.init(time: 9.5, text: "la la"), .init(time: 19.5, text: "la la")])
    }

    @Test func capsLongLines() {
        #expect(Lyrics.parse("[00:01.00]" + String(repeating: "가", count: 5000)).first?.text.count == 200)
    }

    @Test func findsTheLineAfterAnyJump() {
        let lyrics = Lyrics(lines: Lyrics.parse("[00:10.00]one\n[00:20.00]\n[00:30.00]three"), language: nil)
        #expect(lyrics.moment(at: 0) == .init(index: nil, current: "♪", next: "one", nextIndex: 0, changesAt: 10))
        #expect(lyrics.moment(at: 10) == .init(index: 0, current: "one", next: "three", nextIndex: 2, changesAt: 20))
        #expect(lyrics.moment(at: 25) == .init(index: 1, current: "♪", next: "three", nextIndex: 2, changesAt: 30))
        #expect(lyrics.moment(at: 99) == .init(index: 2, current: "three", next: "", nextIndex: nil, changesAt: nil))
        #expect(Lyrics(lines: [], language: nil).moment(at: 5).current == "♪")
    }
}

struct PickingTests {
    private let korean = "[00:01.00]만든 가사 줄 oh yeah"
    private let japanese = "[00:01.00]つくった歌詞の行"
    private let latin = "[00:01.00]made up line"

    private func match(_ id: Int, _ text: String?, album: String = "Hits", duration: Double? = 200) -> LyricsMatch {
        .init(id: id, trackName: "Song", artistName: "Artist", albumName: album, duration: duration,
              instrumental: false, syncedLyrics: text)
    }

    private func song(_ title: String = "Song", album: String = "Album", duration: Double = 200) -> Song {
        .init(title: title, artist: "Artist", album: album, duration: duration, position: 0, isPlaying: true)
    }

    @Test func prefersOriginalScriptOverRomanized() {
        let matches = [match(1, latin), match(2, latin), match(3, japanese), match(4, latin)]
        #expect(matches.best(for: song())?.id == 3)
    }

    @Test func ignoresALoneTranslationOfAnEnglishSong() {
        let matches = [match(1, korean)] + (2...10).map { match($0, latin) }
        #expect(matches.best(for: song())?.id == 2)
    }

    @Test func separatesKoreanAndJapaneseVersions() {
        let matches = [match(1, japanese), match(2, japanese), match(3, korean, album: "Album")]
        #expect(matches.best(for: song())?.id == 3)
        #expect(matches.best(for: song("Song (Japanese Ver.)"))?.id == 1)
        #expect(matches.best(for: song("만든 노래"))?.id == 3)
    }

    @Test func skipsEntriesWithRomanizedCopies() {
        let doubled = "[00:01.00]つくった歌詞\n[00:01.00]tsukutta kashi\n[00:05.00]つぎの行\n[00:05.00]tsugi no gyou"
        #expect([match(1, doubled), match(2, japanese)].best(for: song())?.id == 2)
        #expect([match(1, doubled)].best(for: song())?.id == 1)
    }

    @Test func rejectsWrongLengthAndUnsyncedEntries() {
        #expect([match(1, latin, duration: 240), match(2, nil), match(3, latin, duration: nil)].best(for: song()) == nil)
        #expect([match(1, latin, duration: 203), match(2, latin, duration: 201)].best(for: song())?.id == 2)
        #expect([match(1, latin, duration: 240)].best(for: song(duration: 0))?.id == 1)
    }
}

struct NameTests {
    @Test(arguments: [
        ("Song (feat. Someone)", "Song"), ("Song - Remastered 2011", "Song"), ("노래 [Live]", "노래"),
        ("(Untitled)", "(Untitled)"), ("DDU-DU", "DDU-DU"),
    ])
    func simplifiesTitles(title: String, expected: String) {
        #expect(LyricsService.simplified(title) == expected)
    }

    @Test(arguments: [("Some One & Other", "Some One"), ("山田 太郎", "山田太郎"), ("The Band", "The Band")])
    func simplifiesArtists(artist: String, expected: String) {
        #expect(LyricsService.simplifiedArtist(artist) == expected)
    }
}

struct ChoiceTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    private func match(_ id: Int) -> LyricsMatch {
        .init(id: id, trackName: "Song", artistName: "Artist", albumName: nil, duration: 200, instrumental: false,
              syncedLyrics: "[00:01.00]made up line \(id)")
    }

    private func song(album: String = "Album", duration: Double = 200) -> Song {
        .init(title: "Song", artist: "Artist", album: album, duration: duration, position: 0, isPlaying: true)
    }

    /// The line a freshly opened app shows for the song, or nil when it would have to search.
    private func line(for song: Song) -> String? {
        let library = LyricsLibrary(folder: folder)
        library.follow(song)
        guard case .ready(let lyrics) = library.state else { return nil }
        return lyrics.lines.first?.text
    }

    @Test func remembersAChoiceForEveryReleaseOfTheSong() {
        LyricsLibrary(folder: folder).choose(match(1), for: song())
        #expect(line(for: song()) == "made up line 1")
        #expect(line(for: song(album: "Greatest Hits", duration: 201.4)) == "made up line 1")
        #expect(line(for: song(duration: 0)) == "made up line 1")
        #expect(line(for: song(album: "Japanese Album", duration: 215)) == nil)
    }

    @Test func aNewChoiceReplacesTheOldOne() {
        let library = LyricsLibrary(folder: folder)
        library.choose(match(1), for: song())
        library.choose(match(2), for: song(album: "Greatest Hits"))
        #expect(line(for: song()) == "made up line 2")
    }
}

struct WidgetSongTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000.123)

    private func song(pausedAt: Date? = nil) -> WidgetSong {
        let state = LyricsAttributes.ContentState(title: "Song", artist: "Artist", line: "", nextLine: "",
            songStart: start, songEnd: start.addingTimeInterval(60), position: 0, pausedAt: pausedAt)
        return WidgetSong(state: state, lyrics: Lyrics(
            lines: Lyrics.parse("[00:10.37]one\n[00:20.11]\n[00:30.73]three\n[00:40.00]four"), language: nil))
    }

    @Test func redrawsOnEveryLineUntilTheEnd() {
        let song = song(), dates = song.changes(from: start.addingTimeInterval(12))
        #expect(dates.count == 5)
        #expect(dates.map { song.lines(1, at: $0)[0].text } == ["one", "♪", "three", "four", "four"])
        #expect(dates.map(song.isOver) == [false, false, false, false, true])
    }

    @Test func listsUpcomingLinesWithoutGaps() {
        #expect(song().lines(3, at: start.addingTimeInterval(12)).map(\.text) == ["one", "three", "four"])
        #expect(song().lines(3, at: start).map(\.id) == [-1, 0, 2])
    }

    @Test func holdsStillWhilePaused() {
        let song = song(pausedAt: start.addingTimeInterval(12)), later = start.addingTimeInterval(500)
        #expect(song.changes(from: later) == [later])
        #expect(song.lines(1, at: later)[0].text == "one" && !song.isOver(at: later))
    }

    @Test func reloadsOnlyForRealChanges() {
        var moved = song(), themed = song()
        moved.state.songStart += 0.5
        moved.state.position = 30
        #expect(!moved.differs(from: song()))
        moved.state.songStart += 5
        #expect(moved.differs(from: song()))
        themed.state.theme = .forest
        #expect(themed.differs(from: song()) && song(pausedAt: start).differs(from: song()))
    }
}

struct AutoStartTests {
    @Test func stopIsNotUndoneUntilTheMusicPauses() {
        var auto = AutoStart()
        let first = auto.shouldStart(isPlaying: true)
        auto.started(byItself: true)
        auto.stopped()
        let later = [true, false, true].map { auto.shouldStart(isPlaying: $0) }
        #expect(first)
        #expect(later == [false, false, true])
    }

    @Test func endsAfterTenQuietMinutesUnlessSomeoneTappedStart() {
        let start = Date(timeIntervalSince1970: 0)
        var auto = AutoStart()
        auto.started(byItself: true, at: start)
        let ends = [auto.shouldEnd(isPlaying: true, at: start + 1000),
                    auto.shouldEnd(isPlaying: false, at: start + 1600),
                    auto.shouldEnd(isPlaying: false, at: start + 1601)]
        auto.started(byItself: false, at: start)
        let endsAfterTap = auto.shouldEnd(isPlaying: false, at: start + 9999)
        #expect(ends == [false, false, true])
        #expect(!endsAfterTap)
    }
}
