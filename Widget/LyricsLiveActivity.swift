import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SongLabel(state: context.state)
                    Spacer()
                    SongClock(state: context.state)
                }
                LyricLines(state: context.state, isStale: context.isStale)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "music.note").accessibilityHidden(true)
                }
                DynamicIslandExpandedRegion(.center) {
                    SongLabel(state: context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    SongClock(state: context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LyricLines(state: context.state, isStale: context.isStale)
                }
            } compactLeading: {
                Image(systemName: context.isStale ? "exclamationmark.triangle" : "music.note")
                    .accessibilityLabel(context.isStale ? "Lyrics out of date" : "Lyrics")
            } compactTrailing: {
                Text(context.state.line)
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(maxWidth: 96)
            } minimal: {
                Image(systemName: context.isStale ? "exclamationmark.triangle" : "music.note")
                    .accessibilityLabel(context.isStale ? "Lyrics out of date" : "Lyrics")
            }
        }
    }
}

private struct SongLabel: View {
    let state: LyricsAttributes.ContentState

    var body: some View {
        Text(state.artist.isEmpty ? state.title : "\(state.title) · \(state.artist)")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

/// Runs on the system's clock, so it stays right even when the app stops sending updates.
private struct SongClock: View {
    let state: LyricsAttributes.ContentState

    var body: some View {
        Text(timerInterval: state.songStart...state.songEnd, pauseTime: state.pausedAt, countsDown: false)
            .font(.caption.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .frame(width: 48, alignment: .trailing)
    }
}

private struct LyricLines: View {
    let state: LyricsAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.line).font(.title3.bold()).lineLimit(2)
            Text(isStale ? "Updates stopped" : state.nextLine)
                .font(.subheadline)
                .foregroundStyle(isStale ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
        .contentTransition(.opacity)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
