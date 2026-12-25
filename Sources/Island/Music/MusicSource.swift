import Foundation
import Observation

/// Seconds to wait before starting the helper again after it exits.
nonisolated func restartDelay(attempt: Int) -> Double {
    min(30, 0.5 * pow(2, Double(min(attempt, 10))))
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
                await self?.runOnce()
                if Task.isCancelled { return }
                if Date.now.timeIntervalSince(began) > 10 { attempt = 0 }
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
        do {
            var song = try NowPlaying.decode(line: line)
            if song?.artwork == nil, song?.trackID == current?.trackID {
                song?.artwork = current?.artwork
            }
            guess?.cancel()
            reported = song
            current = song
        } catch {
            // One damaged line is not worth losing the song over.
        }
    }

    private func runOnce() async {
        let process = makeProcess(["stream"])
        let pipe = Pipe(), commands = Pipe()
        process.standardOutput = pipe
        // The helper also leaves when this closes, so it cannot outlive the app.
        process.standardInput = commands
        do { try process.run() } catch { return }
        self.process = process
        input = commands.fileHandleForWriting
        do {
            for try await line in pipe.fileHandleForReading.bytes.lines {
                if Task.isCancelled { break }
                receive(line: line)
            }
        } catch {}
        if process.isRunning { process.terminate() }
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
