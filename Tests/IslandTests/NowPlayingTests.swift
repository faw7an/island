import Foundation
import Testing
@testable import Island

struct NowPlayingTests {
    private let start = Date(timeIntervalSince1970: 1000)

    private func song(_ extra: String) throws -> NowPlaying {
        let line = #"{"title":"A","artist":"B","album":"C","timestamp":1000,"trackID":"x","# + extra + "}"
        return try #require(try NowPlaying.decode(line: line))
    }

    @Test func emptyObjectIsNothing() throws {
        #expect(try NowPlaying.decode(line: "{}") == nil)
    }

    @Test func garbageThrows() {
        #expect(throws: (any Error).self) { try NowPlaying.decode(line: "not json") }
    }

    @Test func positionAdvances() throws {
        let playing = try song(#""duration":100,"elapsed":10,"rate":1"#)
        #expect(playing.position(at: start + 5) == 15)
        #expect(playing.position(at: start + 500) == 100)
        #expect(playing.position(at: start - 60) == 10)
        let paused = try song(#""duration":100,"elapsed":10,"rate":0"#)
        #expect(paused.position(at: start + 5) == 10)
        #expect(!paused.isPlaying)
    }

    @Test(arguments: [#""duration":0,"#, #""duration":null,"#, ""])
    func liveStreamHasNoProgress(duration: String) throws {
        let live = try song(duration + #""elapsed":10,"rate":1,"commands":["seek","toggle"]"#)
        #expect(live.duration == nil)
        #expect(live.progress(at: start + 5) == nil)
        #expect(!live.allows(.seek))
        #expect(live.allows(.toggle))
    }

    @Test func unknownCommandsAllowed() throws {
        #expect(try song(#""elapsed":0,"rate":1,"commands":null"#).allows(.next))
        #expect(try !song(#""elapsed":0,"rate":1,"commands":["toggle"]"#).allows(.next))
        #expect(try song(#""elapsed":0,"rate":1,"commands":["next","somethingNew"]"#).allows(.next))
    }

    @Test(arguments: [
        ("Sean Paul - Give It Up To Me (Official Video)", "Atlantic Records", "org.mozilla.firefox", "Give It Up To Me", "Sean Paul"),
        ("Artist - Song [Official Audio]", "ArtistVEVO", "com.google.Chrome", "Song", "Artist"),
        ("Plain Title", "Someone", "org.mozilla.firefox", "Plain Title", "Someone"),
        ("Help! - Remastered 2009", "The Beatles", "com.apple.Music", "Help! - Remastered 2009", "The Beatles"),
        (" - ", "Someone", "org.mozilla.firefox", " - ", "Someone"),
    ])
    func webTitlesAreSplit(title: String, artist: String, app: String, shownTitle: String, shownArtist: String) throws {
        var web = try song(#""rate":1"#)
        (web.title, web.artist, web.bundleID) = (title, artist, app)
        #expect(web.displayTitle == shownTitle)
        #expect(web.displayArtist == shownArtist)
    }

    @Test func missingTrackIDIsBuilt() throws {
        let a = try #require(try NowPlaying.decode(line: #"{"title":"A","artist":"B"}"#))
        let b = try #require(try NowPlaying.decode(line: #"{"title":"Z","artist":"B"}"#))
        #expect(a.trackID != b.trackID)
    }
}
