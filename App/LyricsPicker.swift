import SwiftUI

/// Lets someone swap in another version when the automatic pick is wrong.
struct LyricsPicker: View {
    let song: Song
    let library: LyricsLibrary

    @Environment(\.dismiss) private var dismiss
    @State private var options: [LyricsMatch]?
    @State private var didFail = false

    var body: some View {
        NavigationStack {
            Group {
                if didFail {
                    ContentUnavailableView("Couldn't load other versions", systemImage: "wifi.exclamationmark",
                        description: Text("Check your connection and try again."))
                } else if let options {
                    if options.isEmpty {
                        ContentUnavailableView("No other versions", systemImage: "text.badge.xmark")
                    } else {
                        List(options) { row($0) }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Choose lyrics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .task {
            do { options = try await library.options(for: song) } catch { didFail = !Task.isCancelled }
        }
    }

    private func row(_ match: LyricsMatch) -> some View {
        Button {
            library.choose(match, for: song)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(Lyrics.parse(match.syncedLyrics ?? "").first { !$0.text.isEmpty }?.text ?? "")
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(details(match)).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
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
