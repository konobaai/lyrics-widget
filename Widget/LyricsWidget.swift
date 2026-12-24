import SwiftUI
import WidgetKit

struct LyricsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Lyrics", provider: LyricsProvider()) { LyricsWidgetView(entry: $0) }
            .configurationDisplayName("Lyrics")
            .description("The line being sung and what comes next.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct LyricsEntry: TimelineEntry {
    let date: Date
    let song: WidgetSong?
}

struct LyricsProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricsEntry { LyricsEntry(date: .now, song: nil) }

    func getSnapshot(in context: Context, completion: @escaping (LyricsEntry) -> Void) {
        completion(LyricsEntry(date: .now, song: .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LyricsEntry>) -> Void) {
        let song = WidgetSong.load()
        let dates = song?.changes(from: .now) ?? [.now]
        // The app asks for a new timeline whenever the song changes.
        completion(Timeline(entries: dates.map { LyricsEntry(date: $0, song: song) }, policy: .never))
    }
}

private struct LyricsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LyricsEntry

    private var song: WidgetSong? { entry.song.flatMap { $0.isOver(at: entry.date) ? nil : $0 } }
    private var palette: Theme.Palette? {
        entry.song.flatMap { $0.state.theme.palette(album: $0.state.albumColor) }
    }

    var body: some View {
        content
            .foregroundStyle(palette == nil ? Color.primary : .white)
            .containerBackground(for: .widget) {
                if let palette { palette.gradient } else { Rectangle().fill(.background) }
            }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline: Label(lines(1)[0].text, systemImage: "music.note")
        case .accessoryRectangular: rolling(font: .headline, rows: 1)
        case .systemSmall: home(font: .headline, rows: 3)
        case .systemLarge: home(slots: 5)
        default: home()
        }
    }

    private func home(slots: Int = 2, font: Font = .title2, rows: Int = 2) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let song {
                HStack {
                    SongLabel(state: song.state)
                    if family != .systemSmall {
                        Spacer()
                        SongClock(state: song.state)
                    }
                }
            }
            rolling(slots: slots, font: font, rows: rows)
        }
    }

    private func rolling(slots: Int = 2, font: Font, rows: Int) -> some View {
        RollingLines(lines: lines(slots), slots: slots, font: font, rows: rows, language: song?.state.language)
    }

    private func lines(_ count: Int) -> [RollingLines.Line] {
        song?.lines(count, at: entry.date)
            ?? [.init(id: -1, text: "Play a song"), .init(id: 0, text: "Then open Lyrics")]
    }
}
