import CoreGraphics
import Testing
@testable import Island

/// The window lists were recorded on a MacBook with a notch, macOS 27.3.
struct FullScreenTests {
    private let screen = CGRect(x: 0, y: 0, width: 1470, height: 956)
    private func window(_ layer: Int, y: CGFloat = 0, height: CGFloat, x: CGFloat = 0, width: CGFloat = 1470) -> FullScreen.Window {
        .init(frame: CGRect(x: x, y: y, width: width, height: height), layer: layer)
    }
    private var menuBar: FullScreen.Window { window(24, height: 33) }
    private var strip: FullScreen.Window { window(25, height: 33) }
    private var dock: FullScreen.Window { window(20, height: 956) }
    private var firefox: FullScreen.Window { window(0, y: 33, height: 923) }
    private func covers(_ windows: FullScreen.Window...) -> Bool {
        FullScreen.covers(screen, notchHeight: 32, windows: windows)
    }

    @Test func fullScreenListsAMenuBarToo() { #expect(covers(strip, menuBar, firefox)) }
    @Test func pullingDownTheMenuBar() { #expect(covers(menuBar, window(0, y: 33, height: 68), firefox)) }
    @Test func dockStillLeavingOrPulledUp() { #expect(covers(strip, menuBar, dock, firefox)) }
    @Test func desktop() {
        #expect(!covers(menuBar, dock))
        #expect(!covers(menuBar, dock, window(0, y: 33, height: 833, x: 221, width: 1249)))
        #expect(!covers(menuBar, dock, firefox)) // only maximised
        #expect(!covers(menuBar, dock, window(19, height: 956))) // Stage Manager
    }
    @Test func playersWithTheirOwnFullScreen() {
        #expect(covers(dock, window(0, height: 956)))
        #expect(covers(dock, window(3, height: 956)))
        #expect(!covers(dock))
    }
    @Test func fullScreenOnAnotherDisplay() {
        #expect(!covers(menuBar, dock, window(0, height: 1080, x: 1470, width: 1920), window(25, height: 24, x: 1470, width: 1920)))
    }
}
