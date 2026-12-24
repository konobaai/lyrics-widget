import ActivityKit
import Foundation

/// Follows the current song and keeps one Live Activity in step with it.
@Observable
final class LyricsSession {
    private(set) var isRunning = false
    private(set) var problem: String?
    private(set) var log: RunLog?
    var showsInIsland = UserDefaults.standard.object(forKey: "showsInIsland") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showsInIsland, forKey: "showsInIsland") }
    }
    let keeper = BackgroundKeeper()

    private var lastSent: LyricsAttributes.ContentState?
    private var loop: Task<Void, Never>?

    func start(keepsAwake: Bool) async {
        guard !isRunning else { return }
        problem = nil
        // An activity can outlive the app that started it, so clear any left from an earlier run.
        await endAll()
        let state = contentState(for: NowPlaying.song())
        do {
            _ = try Activity.request(attributes: LyricsAttributes(), content: content(state))
        } catch {
            problem = "Couldn't start the Live Activity: \(error.localizedDescription)"
            return
        }
        lastSent = state
        isRunning = true
        log = RunLog(keepsAwake: keepsAwake)
        if keepsAwake { keeper.start() }
        loop = Task {
            while !Task.isCancelled {
                await tick()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    func stop() async {
        loop?.cancel()
        loop = nil
        isRunning = false
        keeper.stop()
        await endAll()
    }

    private func endAll() async {
        for activity in Activity<LyricsAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func tick() async {
        let pause = log?.tick() ?? 0
        let isAlive = Activity<LyricsAttributes>.activities.contains {
            $0.activityState == .active || $0.activityState == .stale
        }
        guard isAlive else {
            problem = "iOS ended the Live Activity. Start it again to continue."
            await stop()
            return
        }
        let song = NowPlaying.song()
        let state = contentState(for: song)
        guard needsUpdate(state) else { return }
        lastSent = state
        for activity in Activity<LyricsAttributes>.activities {
            await activity.update(content(state))
        }
        let accepted = Activity<LyricsAttributes>.activities.contains { $0.content.state.line == state.line }
        log?.recordUpdate(pause: pause, position: song?.position ?? 0, accepted: accepted)
    }

    private func needsUpdate(_ new: LyricsAttributes.ContentState) -> Bool {
        guard let old = lastSent else { return true }
        let isPaused = new.pausedAt != nil
        // While playing, the start moves only when someone seeks. While paused, it drifts and means nothing.
        let seeked = !isPaused && abs(new.songStart.timeIntervalSince(old.songStart)) > 1
        return new.title != old.title || new.line != old.line || isPaused != (old.pausedAt != nil) || seeked
            || new.showsInIsland != old.showsInIsland
    }

    private func contentState(for song: Song?) -> LyricsAttributes.ContentState {
        let now = Date.now
        guard let song else {
            return .init(title: "Waiting for music", artist: "", line: "Play something in Apple Music",
                         nextLine: "", songStart: now, songEnd: now, pausedAt: now,
                         showsInIsland: showsInIsland)
        }
        let lines = PlaceholderLyrics.lines(at: song.position)
        let start = now.addingTimeInterval(-song.position)
        return .init(title: song.title, artist: song.artist, line: lines.current, nextLine: lines.next,
                     songStart: start, songEnd: start.addingTimeInterval(max(song.duration, song.position)),
                     pausedAt: song.isPlaying ? nil : now, showsInIsland: showsInIsland)
    }

    private func content(_ state: LyricsAttributes.ContentState) -> ActivityContent<LyricsAttributes.ContentState> {
        // With no update for this long while music plays, the Live Activity labels itself as out of date.
        ActivityContent(state: state, staleDate: state.pausedAt == nil ? .now.addingTimeInterval(15) : nil)
    }
}
