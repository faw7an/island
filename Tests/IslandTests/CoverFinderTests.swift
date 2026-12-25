import Foundation
import Synchronization
import Testing
@testable import Island

struct CoverFinderTests {
    /// Stands in for the network and counts what it is asked.
    private final class Web: Sendable {
        let calls = Mutex<[URL]>([])
        let offline = Mutex(false)
        let results: String
        init(_ results: String) { self.results = results }
        func fetch(_ url: URL) throws -> Data {
            calls.withLock { $0.append(url) }
            if offline.withLock({ $0 }) { throw URLError(.notConnectedToInternet) }
            return url.path == "/search" ? Data(#"{"results":[\#(results)]}"#.utf8) : Data("image".utf8)
        }
        var searches: Int { calls.withLock { $0.filter { $0.path == "/search" }.count } }
    }

    private static func hit(_ song: String, _ artist: String, host: String = "is1-ssl.mzstatic.com") -> String {
        #"{"trackName":"\#(song)","artistName":"\#(artist)","artworkUrl100":"https://\#(host)/a/100x100bb.jpg"}"#
    }

    private func finder(_ web: Web) -> CoverFinder {
        let folder = FileManager.default.temporaryDirectory.appending(path: "island-covers-\(UUID().uuidString)")
        return CoverFinder(folder: folder) { try web.fetch($0) }
    }

    private func song(_ title: String, _ artist: String, app: String = "org.mozilla.firefox", duration: Double? = 200, album: String = "") throws -> NowPlaying {
        var song = try #require(try NowPlaying.decode(line: #"{"title":"x","rate":1}"#))
        (song.title, song.artist, song.bundleID, song.duration, song.album) = (title, artist, app, duration, album)
        return song
    }

    @Test func findsTheMatchingSongOnce() async throws {
        let web = Web(Self.hit("Give It Up to Me (Karaoke)", "Party Band") + "," + Self.hit("(When You Gonna) Give It Up to Me (feat. Keyshia Cole)", "Sean Paul"))
        let finder = finder(web)
        let query = try #require(CoverQuery(song: try song("Sean Paul - Give It Up To Me (Official Video)", "Atlantic Records")))
        #expect(await finder.cover(for: query) == Data("image".utf8))
        #expect(await finder.cover(for: query) == Data("image".utf8))
        #expect(web.searches == 1)
        #expect(web.calls.withLock { $0.last?.absoluteString } == "https://is1-ssl.mzstatic.com/a/300x300bb.jpg")
    }

    @Test func savedCoverSkipsTheWait() async throws {
        let web = Web(Self.hit("Song", "A")), finder = finder(web)
        let query = CoverQuery(title: "Song", artist: "A")
        #expect(await finder.cover(for: query) != nil)
        let start = ContinuousClock.now
        #expect(await finder.cover(for: query, after: 30) != nil)
        #expect(ContinuousClock.now - start < .seconds(10))
    }

    @Test func skippedSongIsNeverSearched() async throws {
        let web = Web(Self.hit("Song", "A")), finder = finder(web)
        let lookup = Task { await finder.cover(for: CoverQuery(title: "Song", artist: "A"), after: 30) }
        lookup.cancel()
        #expect(await lookup.value == nil)
        #expect(web.searches == 0)
    }

    @Test func missIsRememberedButFailureIsNot() async throws {
        let query = try #require(CoverQuery(song: try song("A - Song", "B")))
        let miss = Web(Self.hit("Other", "A")), missFinder = finder(miss)
        #expect(await missFinder.cover(for: query) == nil)
        #expect(await missFinder.cover(for: query) == nil)
        #expect(miss.searches == 1)

        let flaky = Web(Self.hit("Song", "A")), flakyFinder = finder(flaky)
        flaky.offline.withLock { $0 = true }
        #expect(await flakyFinder.cover(for: query) == nil)
        flaky.offline.withLock { $0 = false }
        #expect(await flakyFinder.cover(for: query) != nil)
    }

    @Test func missIsForgottenAfterAWeekAndOldCoversGo() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "island-covers-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        func saved() throws -> [URL] { try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) }
        let miss = Web(Self.hit("Other", "A"))
        let finder = CoverFinder(folder: folder, limit: 4) { try miss.fetch($0) }
        _ = await finder.cover(for: CoverQuery(title: "Song", artist: "A"))
        let file = try #require(try saved().first)
        try FileManager.default.setAttributes([.modificationDate: Date.now - 8 * 86400], ofItemAtPath: file.path)
        _ = await finder.cover(for: CoverQuery(title: "Song", artist: "A"))
        #expect(miss.searches == 2)
        for i in 0..<4 { _ = await finder.cover(for: CoverQuery(title: "Song \(i)", artist: "A")) }
        #expect(try saved().count == 3)
    }

    @Test func picturesOnlyComeFromApple() async throws {
        let finder = finder(Web(Self.hit("Song", "A", host: "example.com")))
        #expect(await finder.cover(for: try #require(CoverQuery(song: try song("A - Song", "B")))) == nil)
    }

    @Test func onlyClearSongsAreLookedUp() throws {
        #expect(CoverQuery(song: try song("Cooking pasta at home", "Some Channel")) == nil)
        #expect(CoverQuery(song: try song("A - Song", "B", duration: 1000)) == nil)
        #expect(CoverQuery(song: try song("A - Song", "B", duration: nil)) == nil)
        #expect(CoverQuery(song: try song("Song", "", app: "com.apple.Music")) == nil)
        #expect(CoverQuery(song: try song("Song", "A", app: "com.apple.Music")) != nil)
        #expect(CoverQuery(song: try song("Song", "A", album: "Album")) != nil)
    }

    @Test(arguments: [
        ("Halo", "Beyonce", "Halo", "Beyoncé", true),
        ("Loser", "Tame Impala", "Loser", "Tame Impala", true),
        ("Loser", "Tame Impala", "Loser (Remix)", "Tame Impala", false),
        ("Loser", "Tame Impala", "Loser", "Beck", false),
        ("Go", "A", "Go Away", "A", false),
        ("Umbrella", "Rihanna ft. JAY-Z", "Umbrella (feat. JAY-Z)", "Rihanna", true),
        ("夜に駆ける", "YOASOBI", "夜に駆ける", "YOASOBI", true),
        ("夜に駆ける", "YOASOBI", "群青", "YOASOBI", false),
    ])
    func matching(title: String, artist: String, foundTitle: String, foundArtist: String, expected: Bool) {
        #expect(CoverQuery(title: title, artist: artist).matches(title: foundTitle, artist: foundArtist) == expected)
    }

    @MainActor @Test func lateCoverIsNotShownOnTheNextSong() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "island-covers-\(UUID().uuidString)")
        let finder = CoverFinder(folder: folder) { url in
            try await Task.sleep(for: .seconds(0.3))
            return url.path == "/search" ? Data(#"{"results":[\#(Self.hit("One", "A"))]}"#.utf8) : Self.pixel
        }
        let music = MusicSource(command: [])
        let model = IslandModel(music: music, sound: SystemAudioTap { _ in throw CancellationError() }, covers: finder, lookupDelay: 0)
        model.looksUpCovers = { true }
        let line = { (title: String) in #"{"title":"\#(title)","artist":"A","album":"Z","rate":1,"duration":100}"# }
        music.receive(line: line("One"))
        for _ in 0..<100 where model.cover == nil { try await Task.sleep(for: .milliseconds(100)) }
        #expect(model.cover != nil)
        music.receive(line: line("Two"))
        #expect(model.cover == nil)
        try await Task.sleep(for: .seconds(1))
        #expect(model.cover == nil)
    }

    private static let pixel = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
}
