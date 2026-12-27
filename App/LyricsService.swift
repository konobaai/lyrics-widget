import Foundation

/// Finds lyrics on LRCLIB, a free public database. Sends only the song's title and artist, or the words someone searches for.
nonisolated struct LyricsService {
    struct Busy: Error { let retryAfter: TimeInterval }

    /// Tries the exact names first, then looser ones, because stores and LRCLIB often spell names differently.
    func best(for song: Song) async throws -> LyricsMatch? {
        let title = Self.simplified(song.title), artist = Self.simplifiedArtist(song.artist)
        var matches = try await search(title: song.title, artist: song.artist)
        if let match = matches.best(for: song) { return match }
        if title != song.title || artist != song.artist {
            try await Task.sleep(for: .milliseconds(300))
            let more = try await search(title: title, artist: artist)
            if let match = more.best(for: song) { return match }
            matches += more
        }
        // Without the artist other songs match too, so ask for the same title and almost the same length.
        if song.duration > 0 {
            try await Task.sleep(for: .milliseconds(300))
            let sameTitle = try await search(title: title, artist: nil).filter {
                Self.simplified($0.trackName ?? "").localizedCaseInsensitiveCompare(title) == .orderedSame
                    && $0.lengthGap(to: song) <= 1.5
            }
            if let match = sameTitle.best(for: song) { return match }
        }
        return matches.first { $0.instrumental == true && $0.lengthGap(to: song) <= 3 }
    }

    func search(title: String, artist: String?) async throws -> [LyricsMatch] {
        var query = [URLQueryItem(name: "track_name", value: title)]
        if let artist, !artist.isEmpty { query.append(URLQueryItem(name: "artist_name", value: artist)) }
        return try await search(query)
    }

    func search(_ words: String) async throws -> [LyricsMatch] {
        try await search([URLQueryItem(name: "q", value: words)])
    }

    private func search(_ query: [URLQueryItem]) async throws -> [LyricsMatch] {
        var url = URLComponents(string: "https://lrclib.net/api/search")!
        url.queryItems = query
        // URLComponents leaves "+" alone, and the server would read it as a space.
        url.percentEncodedQuery = url.percentEncodedQuery?.replacing("+", with: "%2B")
        var request = URLRequest(url: url.url!, timeoutInterval: 20)
        request.setValue("LyricsWidget/0.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 429 {
            let seconds = http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init) ?? 30
            throw Busy(retryAfter: seconds * .random(in: 1...1.3))
        }
        guard http.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode([LyricsMatch].self, from: data)
    }

    /// Drops extras such as "(feat. Someone)" and "- Remastered 2011".
    static func simplified(_ title: String) -> String {
        let short = title.replacing(/\s*[\(\[（【].*?[\)\]）】]/, with: "").replacing(/\s+-\s.*$/, with: "")
            .trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? title : short
    }

    /// Keeps the first artist, and joins Japanese and Korean names that are written with a space.
    static func simplifiedArtist(_ artist: String) -> String {
        let first = artist.split(separator: /\s*(?:,|&|、|\bfeat\.)\s*/).first.map(String.init) ?? artist
        let hasLatin = first.contains { $0.isASCII && $0.isLetter }
        return hasLatin ? first : first.filter { !$0.isWhitespace }
    }
}
