import AppIntents

/// iOS apps can't start themselves when music plays, but a Shortcuts automation can run this when Music opens.
struct StartLyricsIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Lyrics"
    static let description = IntentDescription("Shows live lyrics for the song playing in Apple Music.")

    enum Problem: Error, CustomLocalizedStringResourceConvertible {
        case noAccess, failed(String)

        var localizedStringResource: LocalizedStringResource {
            switch self {
            case .noAccess: "Open Lyrics once and allow access to Apple Music."
            case .failed(let reason): "\(reason)"
            }
        }
    }

    @MainActor func perform() async throws -> some IntentResult {
        guard NowPlaying.hasAccess, await NowPlaying.requestAccess() else { throw Problem.noAccess }
        let session = LyricsSession.shared
        session.watch()
        await session.start(byItself: true)
        if let problem = session.problem { throw Problem.failed(problem) }
        return .result()
    }
}
