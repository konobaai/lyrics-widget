import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    /// iOS cuts off anything taller than this.
    private static let maxHeight: CGFloat = 160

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
            .frame(height: LyricsLiveActivity.maxHeight)
        } dynamicIsland: { context in
            let isOn = context.state.showsInIsland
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
                    if isOn { LyricLines(state: context.state, isStale: context.isStale) }
                }
            } compactLeading: {
                if isOn { StatusIcon(isStale: context.isStale) }
            } compactTrailing: {
                if isOn {
                    Text(context.state.line)
                        .font(.caption2)
                        .lineLimit(1)
                        .frame(maxWidth: 96)
                }
            } minimal: {
                if isOn { StatusIcon(isStale: context.isStale) }
            }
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

private struct SongLabel: View {
    let state: LyricsAttributes.ContentState

    var body: some View {
        Text(state.artist.isEmpty ? state.title : "\(state.title) · \(state.artist)")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

private struct SongClock: View {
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
        .frame(width: 48, alignment: .trailing)
    }
}

private struct LyricLines: View {
    let state: LyricsAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(state.line)
                .font(.largeTitle.bold())
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text(isStale ? "Updates stopped" : state.nextLine)
                .font(.title3)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isStale ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
        .contentTransition(.opacity)
        .typesettingLanguage(.init(identifier: state.language ?? "en"), isEnabled: state.language != nil)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
