import AppKit
import SwiftUI

/// A see-through window over the notch. It never takes the keyboard.
final class IslandPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // Private AppKit questions. macOS draws glass dull and milky in a window without focus, and this
    // one never has it. If a later macOS stops asking, the glass only turns milky again.
    @objc(_hasActiveAppearance) func looksActive() -> Bool { true }
    @objc(_hasKeyAppearance) func looksKey() -> Bool { true }
    @objc(_hasMainAppearance) func looksMain() -> Bool { true }

    // AppKit normally pushes windows below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Accepts the first click even though the window is never key, and shows the right-click menu.
final class IslandHostingView<Content: View>: NSHostingView<Content> {
    var makeMenu: (() -> NSMenu)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = makeMenu?() { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }
}
