import Foundation

enum Presentation: Equatable, Sendable {
    case hidden, notch, closed, peek, open
}

/// Decides what the island shows. No drawing and no timers, so it can be tested on its own.
struct IslandState: Sendable {
    /// Seconds a paused song stays. Zero means it stays.
    var pausedLinger: TimeInterval = 30

    var hovering = false
    var hasSong = false
    var isPlaying = false
    var isFullScreen = false
    var hasNotch = false
    var pausedSince: Date?
    var peekUntil: Date?
    /// Held open for a moment while its look is being changed.
    var previewUntil: Date?

    func presentation(at date: Date) -> Presentation {
        if !hasNotch { return .hidden }
        // Someone changing the look wants to see it, even over a full-screen app.
        if let previewUntil, date < previewUntil { return .open }
        if isFullScreen { return .hidden }
        if hovering { return .open }
        if !hasSong { return .notch }
        if let peekUntil, date < peekUntil { return .peek }
        if isPlaying { return .closed }
        guard let pausedSince else { return .notch }
        return pausedLinger == 0 || date < pausedSince + pausedLinger ? .closed : .notch
    }

    /// When the presentation could next change by itself.
    func nextChange(after date: Date) -> Date? {
        [peekUntil, previewUntil, pausedLinger == 0 ? nil : pausedSince.map { $0 + pausedLinger }]
            .compactMap { $0 }
            .filter { $0 > date }
            .min()
    }
}
