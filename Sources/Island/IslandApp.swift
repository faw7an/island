import AppKit

@main
enum IslandApp {
    @MainActor
    static func main() {
        // Writing to a helper that just died should be an error, not the end of the app.
        signal(SIGPIPE, SIG_IGN)
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
