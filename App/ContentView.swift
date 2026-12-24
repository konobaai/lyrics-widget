import SwiftUI

struct ContentView: View {
    @AppStorage("keepsAwake") private var keepsAwake = true
    @State private var hasAccess = true
    @State private var session = LyricsSession()
    @State private var songToFix: Song?

    var body: some View {
        NavigationStack {
            Form {
                Section { nowPlaying }
                if !keepsAwake || session.keeper.isDenied { frozenWarning }
                Section("Theme") { ThemePicker(selection: $session.theme, albumColor: session.albumColor) }
                Section {
                    Toggle("Keep running when locked", isOn: $keepsAwake)
                        .onChange(of: keepsAwake) {
                            guard session.isRunning else { return }
                            keepsAwake ? session.keeper.start() : session.keeper.stop()
                        }
                } footer: {
                    Text("Uses your approximate location only to stay awake. It is never saved or sent.")
                }
                Section {
                    Toggle("Show in Dynamic Island", isOn: $session.showsInIsland)
                } footer: {
                    Text("Touch and hold the Dynamic Island to see more. When this is off, lyrics stay on the Lock Screen only.")
                }
                if let log = session.log {
                    Section("Test results") {
                        LabeledContent("Updates sent", value: log.updates, format: .number)
                        LabeledContent("Longest pause",
                                       value: "\(log.longestPause.formatted(.number.precision(.fractionLength(1)))) s")
                    }
                }
            }
            .navigationTitle("Lyrics")
            .tint(.accentColor)
            .safeAreaInset(edge: .bottom) { controls }
        }
        .sheet(item: $songToFix) { LyricsPicker(song: $0, library: session.library) }
        .task {
            hasAccess = await NowPlaying.requestAccess()
            if hasAccess { await session.watch() }
        }
    }

    private var frozenWarning: some View {
        Section {
            Label("Lyrics will freeze when you leave this app", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            if session.keeper.isDenied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Link("Allow location in Settings", destination: settings)
            }
        } footer: {
            Text(session.keeper.isDenied
                 ? "iOS pauses the app within seconds unless location is set to While Using the App."
                 : "iOS pauses the app within seconds unless Keep running when locked is on.")
        }
    }

    @ViewBuilder private var nowPlaying: some View {
        if !hasAccess {
            ContentUnavailableView("Music access is off", systemImage: "lock",
                description: Text("Turn on Media & Apple Music for Lyrics in Settings."))
        } else if let song = session.song {
            SongHeader(song: song)
            LyricsPreview(state: session.library.state, position: song.position)
            if session.library.state != .loading {
                Button("Wrong lyrics?") { songToFix = song }
            }
        } else {
            ContentUnavailableView("No song playing", systemImage: "music.note",
                description: Text("Play something in Apple Music."))
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if let problem = session.problem {
                Text(problem).font(.footnote).foregroundStyle(.red)
            }
            Button {
                Task { session.isRunning ? await session.stop() : await session.start(keepsAwake: keepsAwake) }
            } label: {
                Text(session.isRunning ? "Stop Live Activity" : "Start Live Activity")
                    .frame(maxWidth: .infinity)
                    // White in light mode, black on the lighter teal of dark mode.
                    .foregroundStyle(Color(.systemBackground))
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

struct LyricsPreview: View {
    let state: LyricsLibrary.State
    let position: TimeInterval

    var body: some View {
        switch state {
        case .loading: Label("Finding lyrics…", systemImage: "magnifyingglass").foregroundStyle(.secondary)
        case .instrumental: Label("Instrumental", systemImage: "pianokeys").foregroundStyle(.secondary)
        case .missing: Label("No lyrics found for this song", systemImage: "text.badge.xmark").foregroundStyle(.secondary)
        case .failed: Label("Couldn't load lyrics. Trying again soon.", systemImage: "wifi.exclamationmark")
                .foregroundStyle(.secondary)
        case .ready(let lyrics):
            RollingLines(lines: lyrics.upcoming(2, at: position + Lyrics.lead), language: lyrics.language)
                // A fixed height keeps the rest of the screen still while lines change.
                .frame(height: 120)
        }
    }
}
