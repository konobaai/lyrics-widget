import SwiftUI

/// Lets someone swap in another version, or search for the song, when the automatic pick is wrong.
struct LyricsPicker: View {
    let song: Song
    let library: LyricsLibrary

    /// No words means other versions of the playing song. The number makes trying again a new request.
    private struct Request: Equatable {
        var words = ""
        var attempt = 0
    }
    private enum Results { case loading, failed, found([LyricsMatch]) }

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var request = Request()
    @State private var results = Results.loading

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Choose lyrics")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
                .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: "Song title or artist")
                .autocorrectionDisabled()
                .onSubmit(of: .search) { load(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
                .onChange(of: text) { if text.isEmpty, !request.words.isEmpty { load("") } }
        }
        .task(id: request) {
            do {
                let found = request.words.isEmpty
                    ? try await library.options(for: song) : try await library.search(request.words)
                if !Task.isCancelled { results = .found(found) }
            } catch {
                if !Task.isCancelled { results = .failed }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch results {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            ContentUnavailableView {
                Label("Couldn't load lyrics", systemImage: "wifi.exclamationmark")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try again") { load(request.words) }
            }
        case .found(let matches) where matches.isEmpty:
            ContentUnavailableView("No synced lyrics found", systemImage: "magnifyingglass",
                description: Text("Try searching for just the title, or the title in its original language."))
        case .found(let matches):
            List(matches) { row($0) }
        }
    }

    private func load(_ words: String) {
        results = .loading
        request = Request(words: words, attempt: request.attempt + 1)
    }

    private func row(_ match: LyricsMatch) -> some View {
        Button {
            library.choose(match, for: song)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text([match.trackName, match.artistName].compactMap(\.self).joined(separator: " – "))
                    .foregroundStyle(.primary)
                Text(Lyrics.parse(match.syncedLyrics ?? "").first { !$0.text.isEmpty }?.text ?? "")
                    .font(.subheadline)
                Text(details(match)).font(.footnote).foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .tint(.primary)
    }

    private func details(_ match: LyricsMatch) -> String {
        let language = switch match.language {
        case "ja": "Japanese"
        case "ko": "Korean"
        default: "Latin letters"
        }
        let length = Duration.seconds(match.duration ?? 0).formatted(.time(pattern: .minuteSecond))
        return [language, length, match.albumName].compactMap(\.self).joined(separator: " · ")
    }
}
