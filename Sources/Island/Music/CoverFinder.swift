import Foundation

/// A song that is clear enough to look up, and the rule for recognising it in the results.
struct CoverQuery: Equatable, Sendable {
    let title: String
    let artist: String

    init(title: String, artist: String) {
        self.title = title
        self.artist = artist
    }

    /// Nil for anything that does not look like a song, so ordinary videos are never sent anywhere.
    init?(song: NowPlaying) {
        guard let duration = song.duration, duration <= 15 * 60, song.namesASong,
              !song.displayTitle.isEmpty, !song.displayArtist.isEmpty else { return nil }
        self.init(title: song.displayTitle, artist: song.displayArtist)
    }

    var key: String { Self.words(title).joined(separator: " ") + "\u{1f}" + Self.words(artist).joined(separator: " ") }

    func matches(title foundTitle: String, artist foundArtist: String) -> Bool {
        // A remix or karaoke version is another recording, often with another cover.
        let versions: Set<String> = ["remix", "karaoke", "cover", "tribute", "instrumental", "live"]
        guard versions.intersection(Self.words(title)) == versions.intersection(Self.words(foundTitle)) else { return false }
        let mine = Self.words(Self.main(title)), theirs = Self.words(Self.main(foundTitle))
        guard !mine.isEmpty, mine == theirs else { return false }
        let me = Set(Self.words(Self.main(artist))), them = Set(Self.words(Self.main(foundArtist)))
        return !me.isEmpty && !them.isEmpty && (me.isSubset(of: them) || them.isSubset(of: me))
    }

    /// Without bracketed extras or featured artists.
    private static func main(_ text: String) -> String {
        let bare = text.replacing(/[\(\[][^\)\]]*[\)\]]/, with: " ")
            .replacing(/\s(feat|ft|featuring)\b.*/.ignoresCase(), with: "")
            .replacing(/\s-\sTopic$/, with: "")
        return bare.trimmingCharacters(in: .whitespaces).isEmpty ? text : bare
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
            .replacing(/['’]/, with: "")
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}

/// Finds covers in Apple's public music search and keeps them, so each song is looked up once.
/// This is the only code in the app that uses the network.
actor CoverFinder {
    typealias Fetch = @Sendable (URL) async throws -> Data

    private let folder: URL
    private let limit: Int
    private let fetch: Fetch
    private let warmUp: @Sendable () -> Void

    init(folder: URL = .cachesDirectory.appending(path: "dev.faw7an.island/covers"), limit: Int = 400,
         fetch: @escaping Fetch = CoverFinder.download, warmUp: @escaping @Sendable () -> Void = {}) {
        self.folder = folder
        self.limit = limit
        self.warmUp = warmUp
        self.fetch = fetch
    }

    /// The real thing, which also connects to the picture server while the search runs.
    static func online() -> CoverFinder { CoverFinder(warmUp: connectToPictures) }

    /// A saved cover comes back at once. `delay` holds back only the search, so skipping through
    /// songs does not look up every one on the way.
    func cover(for query: CoverQuery, after delay: Double = 0) async -> Data? {
        let file = folder.appending(path: String(CoverRecipe.hash(query.key), radix: 16))
        // An empty file remembers that there was no match, for a week: Apple may add the song later.
        if let saved = try? Data(contentsOf: file), !saved.isEmpty || age(of: file) < 7 * 86400 {
            return saved.isEmpty ? nil : saved
        }
        do {
            try await Task.sleep(for: .seconds(delay))
            warmUp()
            let found = try await search(query)
            try Task.checkCancellation()
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? (found ?? Data()).write(to: file, options: .atomic)
            tidy()
            return found
        } catch {
            return nil // offline or refused: try again next time the song plays
        }
    }

    private func age(of file: URL) -> TimeInterval {
        let saved = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return saved.map { Date.now.timeIntervalSince($0) } ?? .infinity
    }

    /// Lets the oldest covers go, so the folder stays around 10 MB.
    private func tidy() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        guard files.count > limit else { return }
        let ages = files.map { (file: $0, age: age(of: $0)) }.sorted { $0.age < $1.age }
        for old in ages.dropFirst(limit * 3 / 4) { try? FileManager.default.removeItem(at: old.file) }
    }

    private func search(_ query: CoverQuery) async throws -> Data? {
        var address = URLComponents(string: "https://itunes.apple.com/search")!
        address.queryItems = [
            URLQueryItem(name: "term", value: query.artist + " " + query.title),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "15"),
        ]
        let answer = try JSONDecoder().decode(Answer.self, from: try await fetch(address.url!))
        guard let match = answer.results.first(where: { query.matches(title: $0.trackName ?? "", artist: $0.artistName ?? "") }),
              let picture = match.artworkUrl100.flatMap({ URL(string: $0.replacing("100x100bb", with: "300x300bb")) }),
              picture.scheme == "https", picture.host()?.hasSuffix(".mzstatic.com") == true else { return nil }
        return try await fetch(picture)
    }

    private struct Answer: Decodable {
        struct Song: Decodable { var trackName, artistName, artworkUrl100: String? }
        var results: [Song]
    }

    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 10
        settings.httpShouldSetCookies = false
        return URLSession(configuration: settings)
    }()

    /// Sends nothing about the song. Opening the connection early saves about 0.3 s.
    private static func connectToPictures() {
        var request = URLRequest(url: URL(string: "https://is1-ssl.mzstatic.com/")!)
        request.httpMethod = "HEAD"
        session.dataTask(with: request).resume()
    }

    private static func download(_ url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard data.count < 5_000_000 else { throw URLError(.dataLengthExceedsMaximum) }
        return data
    }
}
