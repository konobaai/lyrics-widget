import ActivityKit
import UIKit
import WidgetKit

/// Follows the current song and keeps one Live Activity in step with it.
@Observable
final class LyricsSession {
    /// One session for the app and the shortcut, which can run before any screen exists.
    static let shared = LyricsSession()

    private(set) var song: Song?
    private(set) var isRunning = false
    private(set) var problem: String?
    var showsInIsland = UserDefaults.standard.object(forKey: "showsInIsland") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showsInIsland, forKey: "showsInIsland") }
    }
    var theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .liquidGlass {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    var keepsAwake = UserDefaults.standard.object(forKey: "keepsAwake") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(keepsAwake, forKey: "keepsAwake")
            guard isRunning else { return }
            keepsAwake ? keeper.start() : keeper.stop()
        }
    }
    var startsByItself = UserDefaults.standard.object(forKey: "startsByItself") as? Bool ?? true {
        didSet { UserDefaults.standard.set(startsByItself, forKey: "startsByItself") }
    }
    private(set) var albumColor: Int?
    let keeper = BackgroundKeeper()
    let library = LyricsLibrary()

    private var lastSent: Snapshot?
    private var lastPublished: WidgetSong?
    private var watching: Task<Void, Never>?
    private var autoStart = AutoStart()

    /// What the song is showing right now.
    private struct Snapshot {
        var state: LyricsAttributes.ContentState
        /// Song time of the next change, or nil when nothing more will change.
        var changesAt: TimeInterval?
    }

    /// Runs for as long as the app is open, and in the background while location keeps the app awake.
    func watch() {
        guard watching == nil else { return }
        watching = Task {
            while !Task.isCancelled {
                await tick()
                // Wake right on the next line, but look at least twice a second for skips and song changes.
                let untilNext = lastSent?.changesAt.map { $0 - (song?.position ?? 0) } ?? 0.5
                try? await Task.sleep(for: .seconds(min(0.5, max(0.05, untilNext))))
            }
        }
    }

    func start(byItself: Bool = false) async {
        guard !isRunning else { return }
        problem = nil
        autoStart.started(byItself: byItself)
        // An activity can outlive the app that started it, so clear any left from an earlier run.
        await endAll()
        // The app and the shortcut can both start at once. Only the first one counts.
        guard !isRunning else { return }
        let now = snapshot()
        do {
            _ = try Activity.request(attributes: LyricsAttributes(), content: content(now))
        } catch {
            problem = "Couldn't start the Live Activity: \(error.localizedDescription)"
            return
        }
        lastSent = now
        isRunning = true
        if keepsAwake { keeper.start() }
    }

    func stop() async {
        isRunning = false
        autoStart.stopped()
        keeper.stop()
        await endAll()
    }

    private func endAll() async {
        for activity in Activity<LyricsAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func tick() async {
        let playing = NowPlaying.song()
        // The cover can arrive a moment after the song, so ask again until there is one.
        if playing?.key != song?.key || albumColor == nil { albumColor = NowPlaying.albumColor() }
        song = playing
        if let song { library.follow(song) }
        let now = snapshot()
        publish(now.state)
        let isPlaying = song?.isPlaying == true
        guard isRunning else {
            lastSent = now
            if autoStart.shouldStart(isPlaying: isPlaying), startsByItself, !keepsAwake || keeper.isDecided,
               UIApplication.shared.applicationState == .active {
                await start(byItself: true)
            }
            return
        }
        if autoStart.shouldEnd(isPlaying: isPlaying) {
            await stop()
            return
        }
        let isAlive = Activity<LyricsAttributes>.activities.contains {
            $0.activityState == .active || $0.activityState == .stale
        }
        guard isAlive else {
            problem = "iOS ended the Live Activity. Start it again to continue."
            await stop()
            return
        }
        guard needsUpdate(now) else { return }
        lastSent = now
        for activity in Activity<LyricsAttributes>.activities {
            await activity.update(content(now))
        }
    }

    /// Hands the widgets a whole song at once. iOS limits how often they reload, so only do it when something changed.
    private func publish(_ state: LyricsAttributes.ContentState) {
        guard song == nil || library.state != .loading else { return }
        var new = WidgetSong(state: state)
        if song != nil, case .ready(let lyrics) = library.state { new.lyrics = lyrics }
        guard lastPublished.map(new.differs) ?? true else { return }
        lastPublished = new
        new.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func needsUpdate(_ new: Snapshot) -> Bool {
        guard let old = lastSent else { return true }
        let isPaused = new.state.pausedAt != nil
        // While playing, the start moves only when someone seeks. While paused, it drifts and means nothing.
        let seeked = !isPaused && abs(new.state.songStart.timeIntervalSince(old.state.songStart)) > 1
        return seeked || isPaused != (old.state.pausedAt != nil) || new.state.lineIndex != old.state.lineIndex
            || new.state.line != old.state.line || new.state.nextLine != old.state.nextLine
            || new.state.title != old.state.title || new.state.artist != old.state.artist
            || new.state.showsInIsland != old.state.showsInIsland || new.state.theme != old.state.theme
            || new.state.albumColor != old.state.albumColor
    }

    private func snapshot() -> Snapshot {
        let now = Date.now
        guard let song else {
            return Snapshot(state: .init(title: "Waiting for music", artist: "", line: "Play something in Apple Music",
                                         nextLine: "", songStart: now, songEnd: now, position: 0, pausedAt: now,
                                         showsInIsland: showsInIsland, theme: theme))
        }
        let start = now.addingTimeInterval(-song.position)
        var state = LyricsAttributes.ContentState(
            title: song.title, artist: song.artist, line: "", nextLine: "",
            songStart: start, songEnd: start.addingTimeInterval(max(song.duration, song.position)),
            position: song.position, pausedAt: song.isPlaying ? nil : now, showsInIsland: showsInIsland,
            theme: theme, albumColor: albumColor)
        switch library.state {
        case .ready(let lyrics):
            let moment = lyrics.moment(at: song.position + Lyrics.lead)
            state.line = moment.current
            state.nextLine = moment.next
            state.lineIndex = moment.index ?? -1
            state.nextIndex = moment.nextIndex
            state.language = lyrics.language
            return Snapshot(state: state, changesAt: moment.changesAt.map { $0 - Lyrics.lead })
        case .loading: state.line = "Finding lyrics…"
        case .instrumental: state.line = "Instrumental"
        case .missing: state.line = "No lyrics found"
        case .failed: state.line = "Couldn't load lyrics"
        }
        return Snapshot(state: state)
    }

    private func content(_ now: Snapshot) -> ActivityContent<LyricsAttributes.ContentState> {
        // If the next line is overdue by this much, the Live Activity labels itself as out of date.
        let grace: TimeInterval = 10
        let due = now.changesAt.map { now.state.songStart.addingTimeInterval($0) } ?? now.state.songEnd
        return ActivityContent(state: now.state,
                               staleDate: now.state.pausedAt == nil ? max(due, .now).addingTimeInterval(grace) : nil)
    }
}
