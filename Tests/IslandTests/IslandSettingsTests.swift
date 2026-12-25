import AppKit
import Synchronization
import Testing
@testable import Island

@MainActor struct IslandSettingsTests {
    private func store() -> UserDefaults {
        let name = "island-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func startsDark() {
        let settings = IslandSettings(defaults: store())
        #expect(settings.background == .dark)
        #expect(settings.looksUpCovers && settings.showsGlow && settings.announcesSongs)
        #expect(settings.pausedLinger == 30)
    }

    @Test func changesAreKeptAndResetClearsThem() {
        let defaults = store()
        let settings = IslandSettings(defaults: defaults)
        settings.background = .glass
        settings.clarity = 0.9
        settings.pausedLinger = 0
        settings.opening = .relaxed
        settings.colorsBars = false
        settings.followsSound = true
        let again = IslandSettings(defaults: defaults)
        #expect(again.background == .glass && again.clarity == 0.9 && again.pausedLinger == 0)
        #expect(again.opening == .relaxed && !again.colorsBars && again.followsSound)
        again.reset()
        let fresh = IslandSettings(defaults: defaults)
        #expect(fresh.background == .dark && fresh.clarity == 0.5 && fresh.pausedLinger == 30)
        #expect(fresh.opening == .quick && fresh.colorsBars && !fresh.followsSound)
    }

    @Test func eachBackgroundRemembersWhetherItPopsOut() {
        let defaults = store()
        let settings = IslandSettings(defaults: defaults)
        #expect(!settings.popsOut)
        settings.popsOut = true
        settings.background = .glass
        #expect(settings.popsOut)
        settings.popsOut = false
        settings.background = .dark
        #expect(settings.popsOut)
        let again = IslandSettings(defaults: defaults)
        #expect(again.popsOutDark && !again.popsOutGlass)
        again.reset()
        #expect(!again.popsOutDark && again.popsOutGlass)
    }

    @Test func damagedValuesFallBack() {
        let defaults = store()
        defaults.set("purple", forKey: "background")
        defaults.set(7.0, forKey: "clarity")
        defaults.set(-5.0, forKey: "pausedLinger")
        let settings = IslandSettings(defaults: defaults)
        #expect(settings.background == .dark && settings.clarity == 1 && settings.pausedLinger == 0)
    }

    @Test func changingTheLookShowsTheIslandButOtherSettingsDoNot() {
        let settings = IslandSettings(defaults: store())
        let model = IslandModel(music: MusicSource(command: []), sound: SystemAudioTap { _ in throw CancellationError() }, settings: settings)
        model.setGeometry(NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1470, height: 956), safeTop: 32,
            leftArea: CGRect(x: 0, y: 924, width: 645, height: 32), rightArea: CGRect(x: 824, y: 924, width: 646, height: 32)))
        settings.tapsTrackpad = false
        #expect(model.presentation == .notch)
        settings.clarity = 0.8
        #expect(model.presentation == .open)
    }

    @Test func soundIsOnlyHeardWhenAskedFor() async throws {
        let connections = Mutex(0)
        let count = { connections.withLock { $0 } }
        let settings = IslandSettings(defaults: store())
        let music = MusicSource(command: [])
        let model = IslandModel(music: music, sound: SystemAudioTap { _ in connections.withLock { $0 += 1 }; throw CancellationError() }, settings: settings)
        model.setGeometry(NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1470, height: 956), safeTop: 32,
            leftArea: CGRect(x: 0, y: 924, width: 645, height: 32), rightArea: CGRect(x: 824, y: 924, width: 646, height: 32)))
        music.receive(line: #"{"title":"one","rate":1}"#)
        #expect(model.presentation == .closed)
        try await Task.sleep(for: .milliseconds(300))
        #expect(count() == 0) // connecting is what makes macOS ask
        settings.followsSound = true
        // Reduce Motion keeps the bars still, so then there is nothing to listen for.
        let expected = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 1
        for _ in 0..<50 where count() < expected { try await Task.sleep(for: .milliseconds(50)) }
        #expect(count() == expected)
        settings.reset()
        #expect(!settings.followsSound)
    }

    @Test func clearerGlassIsLighterButNeverBare() {
        let steps = stride(from: 0.0, through: 1, by: 0.1)
        for (a, b) in zip(steps, steps.dropFirst()) {
            #expect(GlassLook.shade(clarity: b) < GlassLook.shade(clarity: a))
            #expect(GlassLook.frost(clarity: b) <= GlassLook.frost(clarity: a))
        }
        #expect(GlassLook.shade(clarity: 1) >= 0.29)
        #expect(GlassLook.frost(clarity: 0) == 1 && GlassLook.frost(clarity: 1) == 0)
    }

    @Test func neverHidingAPausedSong() {
        var state = IslandState()
        state.hasNotch = true
        state.hasSong = true
        state.pausedLinger = 0
        state.pausedSince = .distantPast
        #expect(state.presentation(at: .now) == .closed)
        #expect(state.nextChange(after: .now) == nil)
    }

    @Test func glassCardHangsBelowTheMenuBarAndStaysOpenAcrossTheGap() throws {
        var geometry = try #require(NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1470, height: 956), safeTop: 32,
            leftArea: CGRect(x: 0, y: 924, width: 645, height: 32), rightArea: CGRect(x: 824, y: 924, width: 646, height: 32)))
        geometry.floats = true
        let zone = geometry.hoverZone(for: .open)
        #expect(zone.contains(CGPoint(x: geometry.notch.midX, y: 920))) // the gap
        #expect(zone.minY == 924 - NotchGeometry.gap - NotchGeometry.cardHeight)
    }
}

@MainActor struct SettingsWindowTests {
    @Test(arguments: [(UInt16(53), "\u{1b}", NSEvent.ModifierFlags()), (UInt16(13), "w", NSEvent.ModifierFlags.command)])
    func closesFromTheKeyboard(code: UInt16, text: String, flags: NSEvent.ModifierFlags) async throws {
        let settings = IslandSettings(defaults: UserDefaults(suiteName: "island-tests-window")!)
        let model = IslandModel(music: MusicSource(command: []), sound: SystemAudioTap { _ in throw CancellationError() }, settings: settings)
        let window = SettingsWindow(model: model)
        var closed = false
        window.onClose = { closed = true }
        window.orderFrontRegardless()
        #expect(window.isVisible)
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
        if !window.performKeyEquivalent(with: event) { window.sendEvent(event) }
        #expect(!window.isVisible)
        for _ in 0..<50 where !closed { try await Task.sleep(for: .milliseconds(20)) }
        #expect(closed)
    }
}
