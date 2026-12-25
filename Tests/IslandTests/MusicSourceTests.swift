import Foundation
import Testing
@testable import Island

@MainActor
struct MusicSourceTests {
    private func line(_ track: String, art: String? = nil, rate: Int = 1) -> String {
        let artwork = art.map { #","artwork":"\#(Data($0.utf8).base64EncodedString())""# } ?? ""
        return #"{"title":"\#(track)","trackID":"\#(track)","rate":\#(rate)\#(artwork)}"#
    }

    @Test func badLineKeepsLastSong() {
        let source = MusicSource(command: [])
        source.receive(line: line("one"))
        source.receive(line: "oops {")
        #expect(source.current?.title == "one")
        source.receive(line: "{}")
        #expect(source.current == nil)
    }

    @Test func coverCarriesOver() {
        let source = MusicSource(command: [])
        source.receive(line: line("one", art: "cover"))
        source.receive(line: line("one", rate: 0))
        #expect(source.current?.artwork == Data("cover".utf8))
    }

    @Test func coverDoesNotLeak() {
        let source = MusicSource(command: [])
        source.receive(line: line("one", art: "cover"))
        source.receive(line: line("two"))
        #expect(source.current?.artwork == nil)
    }

    @Test func delays() {
        #expect([0, 1, 2, 10, 5000].map(restartDelay) == [0.5, 1, 2, 30, 30])
    }

    @Test func restartsAfterExit() async throws {
        let log = FileManager.default.temporaryDirectory.appending(path: "island-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: log) }
        let script = #"echo run >> "$0"; printf '{"title":"fa'; sleep 0.05; printf 'ke","rate":1}\n'"#
        let source = MusicSource(command: ["/bin/sh", "-c", script, log.path])
        source.start()
        func runs() -> Int { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").count }
        for _ in 0..<100 where runs() < 2 { try await Task.sleep(for: .milliseconds(100)) }
        source.stop()
        #expect(source.current?.title == "fake")
        #expect(runs() >= 2)
    }

    @Test func buttonPressesReachTheRunningHelper() async throws {
        // Echoes each line it is given back as a song title.
        let script = #"while read -r line; do printf '{"title":"%s","rate":1}\n' "$line"; done"#
        let source = MusicSource(command: ["/bin/sh", "-c", script])
        source.start()
        try await Task.sleep(for: .seconds(0.4))
        source.send(.next)
        try await Task.sleep(for: .seconds(0.3))
        #expect(source.current?.title == "send next")
        source.seek(to: 12)
        try await Task.sleep(for: .seconds(0.3))
        #expect(source.current?.title == "seek 12.0")
        source.stop()
    }

    @Test func ignoredPauseIsUndone() async throws {
        let source = MusicSource(command: [], guessTimeout: 0.2)
        source.receive(line: line("one"))
        source.send(.toggle)
        #expect(source.current?.isPlaying == false)
        for _ in 0..<100 where source.current?.isPlaying != true { try await Task.sleep(for: .milliseconds(100)) }
        #expect(source.current?.isPlaying == true)
    }

    @Test func confirmedPauseStays() async throws {
        let source = MusicSource(command: [], guessTimeout: 0.2)
        source.receive(line: line("one"))
        source.send(.toggle)
        source.receive(line: line("one", rate: 0))
        try await Task.sleep(for: .seconds(0.8))
        #expect(source.current?.isPlaying == false)
    }

    @Test func seekingMovesPositionAtOnce() {
        let source = MusicSource(command: ["/usr/bin/true"])
        source.receive(line: #"{"title":"one","trackID":"one","rate":0,"elapsed":5,"duration":100,"timestamp":1000}"#)
        source.seek(to: 40)
        #expect(source.current?.position(at: .now) == 40)
    }
}
