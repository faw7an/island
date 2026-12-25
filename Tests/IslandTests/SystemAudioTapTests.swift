import Foundation
import Synchronization
import Testing
@testable import Island

@MainActor
struct SystemAudioTapTests {
    private final class Counter: Sendable {
        private let count = Mutex(0)
        var value: Int { count.withLock { $0 } }
        func add() { count.withLock { $0 += 1 } }
    }

    private final class FakeSession: SoundSession {
        private let flag = Mutex(false)
        var ended: Bool { flag.withLock { $0 } }
        func tearDown() { flag.withLock { $0 = true } }
    }

    @Test func waitingForPermissionDoesNotFreezeTheApp() {
        let tap = SystemAudioTap { _ in Thread.sleep(forTimeInterval: 1); return FakeSession() }
        let began = ContinuousClock.now
        tap.start()
        tap.stop()
        #expect(ContinuousClock.now - began < .milliseconds(500))
    }

    @Test func stoppingWhileConnectingStillTearsDown() async throws {
        let session = FakeSession()
        let tap = SystemAudioTap { _ in Thread.sleep(forTimeInterval: 0.2); return session }
        tap.start()
        tap.stop()
        for _ in 0..<100 where !session.ended { try await Task.sleep(for: .milliseconds(100)) }
        #expect(session.ended)
        #expect(tap.levels == nil)
    }

    @Test func newOutputReconnectsOnceAndOnlyWhileRunning() async throws {
        let counter = Counter()
        let tap = SystemAudioTap { _ in counter.add(); return FakeSession() }
        tap.start(); tap.stop(); tap.start()
        try await Task.sleep(for: .seconds(0.3))
        let before = counter.value
        tap.outputChanged()
        try await Task.sleep(for: .seconds(0.3))
        #expect(counter.value == before + 1)
        tap.stop()
        tap.outputChanged()
        try await Task.sleep(for: .seconds(0.3))
        #expect(counter.value == before + 1)
    }

    @Test func levelsArriveAndClearOnStop() async throws {
        let tap = SystemAudioTap { send in send([1, 0, 0, 0]); return FakeSession() }
        tap.start()
        for _ in 0..<100 where tap.levels == nil { try await Task.sleep(for: .milliseconds(100)) }
        #expect(tap.levels == [1, 0, 0, 0])
        tap.stop()
        #expect(tap.levels == nil)
    }
}
