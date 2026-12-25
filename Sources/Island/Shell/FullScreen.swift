import CoreGraphics

/// Works out whether a full-screen app, such as a movie, covers the screen with the notch.
enum FullScreen {
    struct Window {
        let frame: CGRect
        let layer: Int
    }

    private static let dock = 20, menuBar = 24, menuBarStrip = 25

    /// macOS lists a menu bar in full screen too, at least on a Mac with a notch, so its presence proves
    /// nothing. What differs (recorded on macOS 27.3): the desktop always lists the Dock's screen-sized
    /// window; a full-screen space does not, or adds a second strip over the menu bar.
    static func covers(_ screen: CGRect, notchHeight: CGFloat, windows: [Window]) -> Bool {
        let here = windows.filter { $0.frame.intersection(screen).width >= screen.width }
        let isTall = { (window: Window) in window.frame.intersection(screen).height >= screen.height - notchHeight - 8 }
        // Players with their own full screen hide the menu bar and may float above other windows.
        guard here.contains(where: { $0.layer == menuBar }) else {
            return here.contains { (0...menuBarStrip).contains($0.layer) && $0.layer != dock && isTall($0) }
        }
        guard here.contains(where: { $0.layer == 0 && isTall($0) }) else { return false }
        return !here.contains { $0.layer == dock } || here.contains { $0.layer == menuBarStrip && !isTall($0) }
    }
}
