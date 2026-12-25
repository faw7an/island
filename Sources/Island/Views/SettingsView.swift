import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let model: IslandModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                preview
                Picker("Background", selection: $settings.background.animation(.easeInOut(duration: 0.3))) {
                    Text("Dark").tag(IslandSettings.Background.dark)
                    Text("Liquid Glass").tag(IslandSettings.Background.glass)
                }
                .pickerStyle(.segmented)
                Toggle(isOn: $settings.popsOut.animation(.spring(response: 0.42, dampingFraction: 0.76))) {
                    Text("Pop out below the notch")
                    if settings.background == .glass, !settings.popsOut {
                        Text("Joined to the notch, glass also shows the menu bar behind it.")
                    }
                }
                if settings.background == .glass {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Clarity")
                        Slider(value: $settings.clarity, in: 0...1) { Text("Clarity") }
                            minimumValueLabel: { Text("Frosted").font(.caption).foregroundStyle(.secondary) }
                            maximumValueLabel: { Text("Clear").font(.caption).foregroundStyle(.secondary) }
                            .labelsHidden()
                        Text(reduceTransparency
                             ? "Reduce Transparency is on in System Settings, so the island stays dark."
                             : "Clearer glass is harder to read over bright windows.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Toggle("Glow from the cover", isOn: $settings.showsGlow)
                }
                Toggle("Bars match the cover's colour", isOn: $settings.colorsBars)
            } header: { Text("Look") }

            Section("Music") {
                Toggle("Show the name when the song changes", isOn: $settings.announcesSongs)
                Picker("Hide a paused song after", selection: $settings.pausedLinger) {
                    Text("10 seconds").tag(10.0)
                    Text("30 seconds").tag(30.0)
                    Text("2 minutes").tag(120.0)
                    Text("Never").tag(0.0)
                }
                Toggle(isOn: $settings.followsSound) {
                    Text("Bars follow the real sound")
                    Text("macOS will ask to record system audio. Nothing is saved or sent. Otherwise the bars move to a made-up rhythm.")
                }
                Toggle(isOn: $settings.looksUpCovers) {
                    Text("Find missing covers online")
                    Text("Sends the song title and artist to Apple.")
                }
            }

            Section("Behaviour") {
                Picker("Opens when you hover", selection: $settings.opening) {
                    Text("Right away").tag(IslandSettings.Opening.quick)
                    Text("After a moment").tag(IslandSettings.Opening.normal)
                    Text("After a pause").tag(IslandSettings.Opening.relaxed)
                }
                Toggle("Trackpad tap when it opens", isOn: $settings.tapsTrackpad)
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { setLogin($0) }))
            }

            HStack {
                Button("Reset to Defaults") { withAnimation { settings.reset() } }
                Spacer()
                Button("Quit Island") { NSApplication.shared.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 680)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    /// The real open island over a colourful picture, so glass has something to bend.
    private var preview: some View {
        ZStack(alignment: .top) {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.4], [1, 0.5], [0, 1], [0.4, 1], [1, 1],
            ], colors: [.indigo, .blue, .cyan, .purple, .pink, .orange, .blue, .orange, .yellow])
            HStack(spacing: 26) {
                ForEach(0..<9, id: \.self) { _ in Capsule().fill(.white.opacity(0.55)).frame(width: 9) }
            }
            .rotationEffect(.degrees(24)).scaleEffect(1.6)
            IslandView(model: model, forced: .open).allowsHitTesting(false)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("Preview of the island")
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Island could not change opening at login: \(error.localizedDescription)")
            SMAppService.openSystemSettingsLoginItems()
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
