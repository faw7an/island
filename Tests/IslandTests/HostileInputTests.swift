import Foundation
import Testing
@testable import Island

/// Players and web pages choose this text and these numbers, so none of it can be trusted.
@MainActor
struct HostileInputTests {
    @Test func absurdLengthCountsAsALiveStream() throws {
        for length in ["1e300", "18446744073709551615", "-5", "0"] {
            let song = try #require(try NowPlaying.decode(line: #"{"title":"x","rate":1,"duration":\#(length)}"#))
            #expect(song.duration == nil)
        }
        #expect(try NowPlaying.decode(line: #"{"title":"x","duration":36000}"#)?.duration == 36000)
    }

    @Test func endlessTitlesAreCutBeforeTheyAreSearched() throws {
        let title = String(repeating: "(", count: 20_000)
        let song = try #require(try NowPlaying.decode(line: #"{"title":"\#(title)","bundleID":"org.mozilla.firefox"}"#))
        #expect(song.title.count <= 300)
        let began = ContinuousClock.now
        _ = song.displayTitle
        #expect(ContinuousClock.now - began < .seconds(2))
    }

    @Test func unusualLineBreaksInATitleSurvive() async throws {
        let script = #"printf '{"title":"a\342\200\250b","rate":1}\n'; sleep 5"#
        let source = MusicSource(command: ["/bin/sh", "-c", script])
        source.start()
        for _ in 0..<30 where source.current == nil { try await Task.sleep(for: .milliseconds(100)) }
        source.stop()
        #expect(source.current?.title == "a\u{2028}b")
    }

    @Test func songGoesAwayWhenTheHelperCannotStart() async throws {
        let source = MusicSource(command: ["/usr/bin/false"])
        source.receive(line: #"{"title":"one","rate":1}"#)
        source.start()
        for _ in 0..<60 where source.current != nil { try await Task.sleep(for: .milliseconds(100)) }
        source.stop()
        #expect(source.current == nil)
    }
}

struct LineSplitterTests {
    @Test func piecesBecomeWholeLines() {
        var splitter = LineSplitter()
        let pieces = ["ab", "c\nd", "e\n\nf\ng", "\n"].map { splitter.add(Data($0.utf8)).map { String(decoding: $0, as: UTF8.self) } }
        #expect(pieces == [[], ["abc"], ["de", "f"], ["g"]])
    }
}
