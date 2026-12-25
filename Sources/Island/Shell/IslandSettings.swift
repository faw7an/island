import Foundation
import Observation

/// What the owner can change. Saved as soon as it changes.
@MainActor @Observable
final class IslandSettings {
    enum Background: String, CaseIterable { case dark, glass }
    enum Opening: String, CaseIterable {
        case quick, normal, relaxed
        var delay: Double { switch self { case .quick: 0.06; case .normal: 0.2; case .relaxed: 0.45 } }
    }

    var background = Background.dark { didSet { save(background.rawValue, "background") } }
    /// 0 is frosted and dark, 1 is as clear as glass gets.
    var clarity = 0.5 { didSet { save(clarity, "clarity") } }
    /// Whether the island opens as a card below the notch instead of growing out of it.
    /// Kept for each background, since they suit different answers.
    var popsOutDark = false { didSet { save(popsOutDark, "popsOutDark") } }
    var popsOutGlass = true { didSet { save(popsOutGlass, "popsOutGlass") } }
    var popsOut: Bool {
        get { background == .glass ? popsOutGlass : popsOutDark }
        set { if background == .glass { popsOutGlass = newValue } else { popsOutDark = newValue } }
    }
    var showsGlow = true { didSet { save(showsGlow, "showsGlow") } }
    var colorsBars = true { didSet { save(colorsBars, "colorsBars") } }
    /// Off until asked for: it makes macOS ask to "record system audio", which is a lot to ask for four bars.
    var followsSound = false { didSet { save(followsSound, "followsSound") } }
    var announcesSongs = true { didSet { save(announcesSongs, "announcesSongs") } }
    /// Seconds a paused song stays beside the notch. Zero means it stays.
    var pausedLinger = 30.0 { didSet { save(pausedLinger, "pausedLinger") } }
    var looksUpCovers = true { didSet { save(looksUpCovers, "looksUpCovers") } }
    var opening = Opening.quick { didSet { save(opening.rawValue, "opening") } }
    var tapsTrackpad = true { didSet { save(tapsTrackpad, "tapsTrackpad") } }

    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var isLoading = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isLoading = true
        background = defaults.string(forKey: "background").flatMap(Background.init) ?? .dark
        clarity = min(1, max(0, defaults.object(forKey: "clarity") as? Double ?? 0.5))
        popsOutDark = defaults.object(forKey: "popsOutDark") as? Bool ?? false
        popsOutGlass = defaults.object(forKey: "popsOutGlass") as? Bool ?? true
        showsGlow = defaults.object(forKey: "showsGlow") as? Bool ?? true
        colorsBars = defaults.object(forKey: "colorsBars") as? Bool ?? true
        followsSound = defaults.object(forKey: "followsSound") as? Bool ?? false
        announcesSongs = defaults.object(forKey: "announcesSongs") as? Bool ?? true
        pausedLinger = max(0, defaults.object(forKey: "pausedLinger") as? Double ?? 30)
        looksUpCovers = defaults.object(forKey: "looksUpCovers") as? Bool ?? true
        opening = defaults.string(forKey: "opening").flatMap(Opening.init) ?? .quick
        tapsTrackpad = defaults.object(forKey: "tapsTrackpad") as? Bool ?? true
        isLoading = false
    }

    func reset() {
        background = .dark
        clarity = 0.5
        popsOutDark = false
        popsOutGlass = true
        showsGlow = true
        colorsBars = true
        followsSound = false
        announcesSongs = true
        pausedLinger = 30
        looksUpCovers = true
        opening = .quick
        tapsTrackpad = true
    }

    private func save(_ value: Any, _ key: String) {
        guard !isLoading else { return }
        defaults.set(value, forKey: key)
        onChange()
    }
}
