import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let margin: CGFloat = 60

    private let panel = IslandPanel()
    private let model: IslandModel
    private var monitors: [Any] = []
    private var settingsWindow: SettingsWindow?
    /// Listing every window is slow, and the pointer moves a hundred times a second.
    private var lastCheck = Date.distantPast

    override init() {
        let script = Bundle.main.url(forResource: "nowplaying", withExtension: "js")
        let command = script.map { ["/usr/bin/osascript", "-l", "JavaScript", $0.path] } ?? []
        model = IslandModel(music: MusicSource(command: command))
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let view = IslandHostingView(rootView: IslandView(model: model))
        view.sizingOptions = []
        view.makeMenu = { [weak self] in self?.menu() ?? NSMenu() }
        panel.contentView = view
        model.openSettings = { [weak self] in self?.showSettings() }

        let screens = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        screens.addObserver(self, selector: #selector(placePanel), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        workspace.addObserver(self, selector: #selector(placePanel), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(placePanel), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(placePanel), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)

        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.pointerMoved() }
        }) { monitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.pointerMoved() }
            return event
        }) { monitors.append(monitor) }

        placePanel()
        watchForFullScreen()
        model.music.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.music.stop()
        model.sound.stop()
    }

    @objc private func placePanel() {
        // Only the built-in screen has a notch, whichever screen is the main one.
        let geometry = NSScreen.screens.lazy.compactMap { screen in
            NotchGeometry(screenFrame: screen.frame, safeTop: screen.safeAreaInsets.top,
                          leftArea: screen.auxiliaryTopLeftArea, rightArea: screen.auxiliaryTopRightArea)
        }.first
        model.setGeometry(geometry)
        guard let geometry else {
            // The lid closed or the screen went away, perhaps with the pointer still on the island.
            panel.ignoresMouseEvents = true
            model.setHovering(false)
            return panel.orderOut(nil)
        }
        let open = geometry.frame(for: .open), peek = geometry.frame(for: .peek)
        let width = max(open.width, peek.width) + Self.margin * 2, height = NotchGeometry.gap + NotchGeometry.cardHeight + geometry.notch.height + Self.margin
        panel.setFrame(CGRect(x: geometry.notch.midX - width / 2, y: geometry.screenFrame.maxY - height,
                              width: width, height: height), display: true)
        panel.orderFrontRegardless()
        spaceChanged()
    }

    @objc private func spaceChanged() {
        checkFullScreen()
        // The window list settles a moment after the switch animation.
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            checkFullScreen()
        }
    }

    private func checkFullScreen() {
        lastCheck = .now
        guard let geometry = model.geometry, let primary = NSScreen.screens.first else { return }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        // Window lists measure from the top of the primary screen.
        let screen = geometry.screenFrame.offsetBy(dx: 0, dy: 2 * (primary.frame.maxY - geometry.screenFrame.midY) - primary.frame.maxY)
        let listed = windows.compactMap { window -> FullScreen.Window? in
            guard let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  let layer = window[kCGWindowLayer as String] as? Int else { return nil }
            return FullScreen.Window(frame: frame, layer: layer)
        }
        model.setFullScreen(FullScreen.covers(screen, notchHeight: geometry.notch.height, windows: listed))
    }

    /// Some players fill the screen without telling anyone, so keep looking while something plays.
    private func watchForFullScreen() {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.model.isFullScreen || self.model.music.current?.isPlaying == true else { return }
                self.checkFullScreen()
            }
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
    }

    private func pointerMoved() {
        guard let geometry = model.geometry else { return }
        var inside = geometry.hoverZone(for: model.presentation).contains(NSEvent.mouseLocation)
        // Never open over a movie, nor take its clicks.
        if inside, panel.ignoresMouseEvents, Date.now.timeIntervalSince(lastCheck) > 0.2 { checkFullScreen() }
        if model.isFullScreen { inside = false }
        // Keep hold of a drag that strays outside, such as a long scrub.
        let dragging = !panel.ignoresMouseEvents && NSEvent.pressedMouseButtons & 1 != 0
        if !inside, dragging, !model.isFullScreen { return }
        // Opening while a window is being dragged past would be a surprise.
        if inside, panel.ignoresMouseEvents, NSEvent.pressedMouseButtons != 0 { return }
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }
        model.setHovering(inside)
    }

    private func menu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Island", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        return menu
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let window = SettingsWindow(model: model)
            // Kept, its live preview would go on using memory and following the song.
            window.onClose = { [weak self] in self?.settingsWindow = nil }
            settingsWindow = window
        }
        settingsWindow?.show()
    }

    /// Opening the app again, from Finder or Spotlight, is another way in.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }
}
