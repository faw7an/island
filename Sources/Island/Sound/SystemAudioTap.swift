import CoreAudio
import Foundation
import Observation

/// One running connection to the system's sound.
protocol SoundSession: Sendable {
    func tearDown()
}

/// Live bar heights from what the Mac is playing. `levels` is nil whenever real sound is not
/// available (no permission, setup failed, only silence), and the bars then use a made-up rhythm.
@MainActor @Observable
final class SystemAudioTap {
    typealias Connect = @Sendable (_ onLevels: @escaping @Sendable ([Double]?) -> Void) throws -> any SoundSession

    /// The bars read this at their own pace. Not observed, or every reading would redraw the island.
    @ObservationIgnored private(set) var levels: [Double]?

    @ObservationIgnored private let connect: Connect
    @ObservationIgnored private var session: (any SoundSession)?
    @ObservationIgnored private var isListening = false
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var generation = 0
    /// Connecting can wait for as long as the permission prompt is on screen, so never do it on the main thread.
    @ObservationIgnored private let control = DispatchQueue(label: "dev.faw7an.island.sound.control")

    init(connect: @escaping Connect = { try TapSession(onLevels: $0) }) {
        self.connect = connect
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        open()
        listenForOutputChanges()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        close()
    }

    private func open() {
        generation += 1
        let mine = generation
        control.async { [connect, control, weak self] in
            let made = try? connect { levels in
                Task { @MainActor in
                    guard let self, self.generation == mine else { return }
                    self.levels = levels
                }
            }
            guard let made else { return }
            Task { @MainActor in
                if let self, self.generation == mine { self.session = made }
                else { control.async { made.tearDown() } } // stopped while still connecting
            }
        }
    }

    private func close() {
        generation += 1
        if let session { control.async { session.tearDown() } }
        session = nil
        levels = nil
    }

    private static let defaultOutput = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    /// Headphones in or out: the old session is tied to the old device, so make a new one.
    func outputChanged() {
        guard isRunning else { return }
        close()
        open()
    }

    /// Registered once and kept. Swift wraps the block anew on every call, so removing it silently fails.
    private func listenForOutputChanges() {
        guard !isListening else { return }
        isListening = true
        var address = Self.defaultOutput
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { @Sendable [weak self] _, _ in
            Task { @MainActor in self?.outputChanged() }
        }
    }
}

private struct AudioFailure: Error { let status: OSStatus }

/// Owns one Core Audio tap. Everything is torn down when it is released.
private final class TapSession: SoundSession, @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.faw7an.island.sound", qos: .userInteractive)
    private let lock = NSLock()
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var callback: AudioDeviceIOProcID?

    init(onLevels: @escaping @Sendable ([Double]?) -> Void) throws {
        do {
            try build(onLevels: onLevels)
        } catch {
            tearDown()
            throw error
        }
    }

    deinit { tearDown() }

    private func build(onLevels: @escaping @Sendable ([Double]?) -> Void) throws {
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check(AudioHardwareCreateProcessTap(description, &tap))

        var format = AudioStreamBasicDescription()
        try read(tap, kAudioTapPropertyFormat, into: &format)
        var output = AudioObjectID(kAudioObjectUnknown)
        try read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, into: &output)
        var uid: Unmanaged<CFString>?
        try read(output, kAudioDevicePropertyDeviceUID, into: &uid)
        guard let outputUID = uid?.takeRetainedValue() as String?, format.mSampleRate > 0 else {
            throw AudioFailure(status: kAudioHardwareUnspecifiedError)
        }

        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Island",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true,
            ]],
        ]
        try check(AudioHardwareCreateAggregateDevice(settings as CFDictionary, &device))

        let analyser = Analyser(sampleRate: format.mSampleRate, onLevels: onLevels)
        // Runs on our own queue rather than the realtime thread, so ordinary Swift is fine here.
        try check(AudioDeviceCreateIOProcIDWithBlock(&callback, device, queue) { @Sendable _, input, _, _, _ in
            analyser.consume(input)
        })
        try check(AudioDeviceStart(device, callback))
    }

    func tearDown() {
        lock.lock()
        defer { lock.unlock() }
        if device != kAudioObjectUnknown {
            if let callback {
                AudioDeviceStop(device, callback)
                AudioDeviceDestroyIOProcID(device, callback)
            }
            AudioHardwareDestroyAggregateDevice(device)
        }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        callback = nil
        device = AudioObjectID(kAudioObjectUnknown)
        tap = AudioObjectID(kAudioObjectUnknown)
    }

    private func check(_ status: OSStatus) throws {
        guard status == noErr else { throw AudioFailure(status: status) }
    }

    private func read<Value>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, into value: inout Value) throws {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<Value>.size)
        try withUnsafeMutablePointer(to: &value) {
            try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0))
        }
    }
}

/// Only touched from the tap's serial queue.
private final class Analyser: @unchecked Sendable {
    private var splitter: BandSplitter
    private var pending: [Float] = []
    private var silentSamples = 0
    private let batch: Int
    private let silenceLimit: Int
    private let onLevels: @Sendable ([Double]?) -> Void

    init(sampleRate: Double, onLevels: @escaping @Sendable ([Double]?) -> Void) {
        splitter = BandSplitter(sampleRate: sampleRate)
        batch = Int(sampleRate / 24)
        silenceLimit = Int(sampleRate * 2)
        self.onLevels = onLevels
    }

    func consume(_ input: UnsafePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        // The tap's stream comes last; the output device may add streams of its own before it.
        guard let buffer = buffers.last, let data = buffer.mData else { return }
        let channels = max(1, Int(buffer.mNumberChannels))
        let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
        let samples = UnsafeBufferPointer(start: data.assumingMemoryBound(to: Float.self), count: count)
        for i in stride(from: 0, to: count, by: channels) { pending.append(samples[i]) }
        guard pending.count >= batch else { return }

        // Without permission macOS delivers perfect silence instead of an error.
        silentSamples = pending.allSatisfy { $0 == 0 } ? silentSamples + pending.count : 0
        let levels = splitter.levels(for: pending)
        pending.removeAll(keepingCapacity: true)
        onLevels(silentSamples > silenceLimit ? nil : levels)
    }
}
