import AppKit
import SwiftUI

/// The one ordinary window. Closes with Command-W or Escape, since the app has no menu bar.
final class SettingsWindow: NSWindow {
    var onClose: () -> Void = {}

    init(model: IslandModel) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Island Settings"
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        collectionBehavior = [.moveToActiveSpace]
        let view = NSHostingView(rootView: SettingsView(model: model))
        contentView = view
        setContentSize(view.fittingSize)
    }

    func show() {
        if !isVisible { centre() }
        NSApplication.shared.activate()
        makeKeyAndOrderFront(nil)
    }

    /// `center()` sits a window above the middle. This is the true middle of the screen the pointer is on.
    private func centre() {
        let pointer = NSEvent.mouseLocation
        guard let area = (NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main)?.visibleFrame else { return center() }
        setFrameOrigin(CGPoint(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2))
    }

    override func close() {
        super.close()
        // Not now: the window is still in the middle of handling the click or key that closed it.
        Task { if !isVisible { onClose() } }
    }

    // The form swallows Escape before `cancelOperation` would see it.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 { performClose(nil) } else { super.sendEvent(event) }
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, event.charactersIgnoringModifiers == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
