import Foundation
import Testing
@testable import Island

struct IslandStateTests {
    private let now = Date(timeIntervalSince1970: 1000)
    private func state(_ change: (inout IslandState) -> Void) -> Presentation {
        var state = IslandState()
        state.hasNotch = true
        state.hasSong = true
        state.isPlaying = true
        change(&state)
        return state.presentation(at: now)
    }

    @Test func noNotchHides() { #expect(state { $0.hasNotch = false; $0.hovering = true } == .hidden) }
    @Test func fullScreenAlwaysHides() {
        #expect(state { $0.isFullScreen = true } == .hidden)
        #expect(state { $0.isFullScreen = true; $0.hovering = true } == .hidden)
        #expect(state { $0.isFullScreen = true; $0.peekUntil = now + 1 } == .hidden)
    }
    @Test func hoverOpens() {
        #expect(state { $0.hovering = true } == .open)
        #expect(state { $0.hovering = true; $0.hasSong = false } == .open)
    }
    @Test func noSongIsPlainNotch() { #expect(state { $0.hasSong = false; $0.peekUntil = now + 1 } == .notch) }
    @Test func peekEnds() {
        #expect(state { $0.peekUntil = now + 1 } == .peek)
        #expect(state { $0.peekUntil = now - 1 } == .closed)
    }
    @Test func pausedTucksAwayAfterThirtySeconds() {
        #expect(state { $0.isPlaying = false; $0.pausedSince = now - 29 } == .closed)
        #expect(state { $0.isPlaying = false; $0.pausedSince = now - 31 } == .notch)
    }
    @Test func nextChangeIsTheEarliestDeadline() {
        var state = IslandState()
        #expect(state.nextChange(after: now) == nil)
        state.pausedSince = now
        state.peekUntil = now + 2.5
        #expect(state.nextChange(after: now) == now + 2.5)
        #expect(state.nextChange(after: now + 3) == now + 30)
    }
}
