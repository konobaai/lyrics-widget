import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    /// iOS cuts off anything taller than this.
    private static let maxHeight: CGFloat = 160

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsAttributes.self) { context in
            let palette = context.state.theme.palette(album: context.state.albumColor)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SongLabel(state: context.state)
                    Spacer()
                    SongClock(state: context.state)
                }
                LyricLines(state: context.state, isStale: context.isStale)
            }
            .padding()
            .frame(height: LyricsLiveActivity.maxHeight)
            .foregroundStyle(.white)
            .background { palette?.gradient }
            // A see-through tint is what makes iOS draw real glass here. The smoke keeps white text readable.
            .activityBackgroundTint(palette?.bottom ?? .black.opacity(0.3))
        } dynamicIsland: { context in
            let isOn = context.state.showsInIsland
            let accent = context.state.theme.palette(album: context.state.albumColor)?.accent ?? .white
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if isOn {
                        SongLabel(state: context.state)
                            .dynamicIsland(verticalPlacement: .belowIfTooWide)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if isOn { SongClock(state: context.state) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if isOn {
                        LyricLines(state: context.state, isStale: context.isStale)
                            // Fills the Island to maxHeight. Without it, the Island resizes on every longer line.
                            .frame(height: 92)
                            .foregroundStyle(accent)
                    }
                }
            } compactLeading: {
                if isOn { StatusIcon(isStale: context.isStale).foregroundStyle(accent) }
            } compactTrailing: {
                if isOn {
                    Text(context.state.line)
                        .font(.caption2)
                        .foregroundStyle(accent)
                        .lineLimit(1)
                        .frame(maxWidth: 96)
                        .id(context.state.lineIndex)
                        .transition(.push(from: .bottom))
                }
            } minimal: {
                if isOn { StatusIcon(isStale: context.isStale).foregroundStyle(accent) }
            }
            .keylineTint(accent)
            // The default margins let the rounded corners clip the clock and the bottom line.
            .contentMargins(.all, 24, for: .expanded)
        }
    }
}

private struct StatusIcon: View {
    let isStale: Bool

    var body: some View {
        Image(systemName: isStale ? "exclamationmark.triangle" : "music.note")
            .accessibilityLabel(isStale ? "Lyrics out of date" : "Lyrics")
    }
}

struct SongLabel: View {
    let state: LyricsAttributes.ContentState

    var body: some View {
        Text(state.artist.isEmpty ? state.title : "\(state.title) · \(state.artist)")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .contentTransition(.identity)
    }
}

struct SongClock: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    let state: LyricsAttributes.ContentState

    var body: some View {
        Group {
            if isDimmed {
                // On the dimmed always-on screen iOS shows a running clock as "1:--",
                // so show the exact time of the latest lyric line instead.
                Text(Duration.seconds(state.position), format: .time(pattern: .minuteSecond))
            } else {
                Text(timerInterval: state.songStart...state.songEnd, pauseTime: state.pausedAt, countsDown: false)
            }
        }
        .font(.caption.monospacedDigit())
        .multilineTextAlignment(.trailing)
        .contentTransition(.identity)
        .frame(width: 48, alignment: .trailing)
    }
}

private struct LyricLines: View {
    let state: LyricsAttributes.ContentState
    let isStale: Bool

    var body: some View {
        RollingLines(lines: lines, language: state.language)
            .overlay(alignment: .bottomLeading) {
                if isStale { Text("Updates stopped").font(.subheadline.bold()).foregroundStyle(.orange) }
            }
    }

    private var lines: [RollingLines.Line] {
        let current = RollingLines.Line(id: state.lineIndex, text: state.line)
        guard !isStale, let index = state.nextIndex else { return [current] }
        return [current, .init(id: index, text: state.nextLine)]
    }
}
