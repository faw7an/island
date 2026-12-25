import Foundation
import Observation
import Synchronization

/// Seconds to wait before starting the helper again after it exits.
nonisolated func restartDelay(attempt: Int) -> Double {
    min(30, 0.5 * pow(2, Double(min(attempt, 10))))
}

/// Cuts the helper's output into lines. Only at real line ends: `bytes.lines` also cuts at the unusual
/// ones a title may contain, and reads one byte at a time, which is slow for covers.
struct LineSplitter: Sendable {
    private var rest = Data()

    mutating func add(_ data: Data) -> [Data] {
        guard let end = data.lastIndex(of: 0x0A) else {
            rest.append(data)
            return []
        }
        let whole = rest + data[..<end]
        rest = Data(data[data.index(after: end)...])
        return whole.split(separator: 0x0A).map { Data($0) }
    }
}

/// The only code that knows how music is read and controlled: it runs the helper script,
/// keeps it alive, and turns its output into `current`.
@MainActor @Observable
final class MusicSource {
    private(set) var current: NowPlaying? {
        didSet { if current != oldValue { onChange?() } }
    }
    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored private let command: [String]
    @ObservationIgnored private let guessTimeout: Double
    /// The last song the helper itself reported, without any guesses of ours.
    @ObservationIgnored private var reported: NowPlaying?
    @ObservationIgnored private var guess: Task<Void, Never>?
    @ObservationIgnored private var process: Process?
    @ObservationIgnored private var input: FileHandle?
    @ObservationIgnored private var reader: Task<Void, Never>?

    /// `command` is the executable followed by its arguments, without the verb (`stream`, `send`, `seek`).
    init(command: [String], guessTimeout: Double = 2) {
        self.command = command
        self.guessTimeout = guessTimeout
    }

    func start() {
        guard reader == nil, !command.isEmpty else { return }
        reader = Task { [weak self] in
            var attempt = 0
            while !Task.isCancelled {
                let began = Date.now
                let answered = await self?.runOnce() ?? false
                if Task.isCancelled { return }
                if Date.now.timeIntervalSince(began) > 10 { attempt = 0 }
                // A helper that keeps failing knows nothing about the song any more.
                if !answered, attempt >= 2 { self?.take(nil) }
                try? await Task.sleep(for: .seconds(restartDelay(attempt: attempt)))
                attempt += 1
            }
        }
    }

    func stop() {
        reader?.cancel()
        reader = nil
        process?.terminate()
        process = nil
        input = nil
    }

    func send(_ command: MediaCommand) {
        guard command != .seek else { return }
        if command == .toggle, var song = current {
            // Show the change now rather than after the player answers.
            song.elapsed = song.position(at: .now)
            song.timestamp = .now
            song.rate = song.isPlaying ? 0 : 1
            show(guess: song)
        }
        tell("send \(command.rawValue)")
    }

    func seek(to seconds: Double) {
        if var song = current {
            song.elapsed = seconds
            song.timestamp = .now
            show(guess: song)
        }
        tell("seek \(seconds)")
    }

    /// The helper only speaks up when something changes, so a command the player ignored brings no answer.
    private func show(guess song: NowPlaying) {
        current = song
        guess?.cancel()
        guess = Task { [weak self, guessTimeout] in
            try? await Task.sleep(for: .seconds(guessTimeout))
            guard !Task.isCancelled, let self else { return }
            self.current = self.reported
        }
    }

    func receive(line: String) {
        // One damaged line is not worth losing the song over.
        if let song = Report(line: Data(line.utf8)) { take(song.song) }
    }

    private struct Report: Sendable {
        let song: NowPlaying?
        init?(line: Data) {
            do { song = try NowPlaying.decode(line: line) } catch { return nil }
        }
    }

    private func take(_ report: NowPlaying?) {
        var song = report
        if song?.artwork == nil, song?.trackID == current?.trackID {
            song?.artwork = current?.artwork
        }
        guess?.cancel()
        reported = song
        current = song
    }

    /// Reads and decodes away from the main thread, since a cover can be megabytes of text.
    private static func reports(from output: FileHandle) -> AsyncStream<Report> {
        AsyncStream { reports in
            let splitter = Mutex(LineSplitter())
            output.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty else {
                    handle.readabilityHandler = nil
                    return reports.finish()
                }
                for line in splitter.withLock({ $0.add(data) }) {
                    if let report = Report(line: line) { reports.yield(report) }
                }
            }
        }
    }

    /// Whether the helper said anything before it ended.
    private func runOnce() async -> Bool {
        let process = makeProcess(["stream"])
        let pipe = Pipe(), commands = Pipe()
        process.standardOutput = pipe
        // The helper also leaves when this closes, so it cannot outlive the app.
        process.standardInput = commands
        do { try process.run() } catch { return false }
        self.process = process
        input = commands.fileHandleForWriting
        var answered = false
        for await report in Self.reports(from: pipe.fileHandleForReading) {
            if Task.isCancelled { break }
            answered = true
            take(report.song)
        }
        pipe.fileHandleForReading.readabilityHandler = nil
        if process.isRunning { process.terminate() }
        return answered
    }

    /// Uses the helper that is already running: starting a new one takes most of a second.
    private func tell(_ line: String) {
        try? input?.write(contentsOf: Data((line + "\n").utf8))
    }

    private func makeProcess(_ arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command[0])
        process.arguments = Array(command.dropFirst()) + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }
}
