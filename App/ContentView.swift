import SwiftUI

struct ContentView: View {
    @State private var hasAccess = true
    @State private var session = LyricsSession()

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                if !hasAccess {
                    ContentUnavailableView("Music access is off", systemImage: "lock",
                        description: Text("Turn on Media & Apple Music for Lyrics in Settings."))
                } else if let song = NowPlaying.song() {
                    SongHeader(song: song).padding()
                } else {
                    ContentUnavailableView("No song playing", systemImage: "music.note",
                        description: Text("Play something in Apple Music."))
                }
            }
            .navigationTitle("Lyrics")
            .safeAreaInset(edge: .bottom) { controls }
        }
        .task { hasAccess = await NowPlaying.requestAccess() }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if let problem = session.problem {
                Text(problem).font(.footnote).foregroundStyle(.red)
            }
            Button {
                Task { session.isRunning ? await session.stop() : await session.start() }
            } label: {
                Text(session.isRunning ? "Stop Live Activity" : "Start Live Activity")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
        .padding()
    }
}

struct SongHeader: View {
    let song: Song

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(song.title).font(.title2.bold())
            Text(song.artist).foregroundStyle(.secondary)
            Text(Duration.seconds(song.position), format: .time(pattern: .minuteSecond))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
