import AVFoundation
import Observation
import ScreenCaptureKit

/// Żadne próbki nie są zapisywane. Canvas otrzymuje wyłącznie chwilową amplitudę.
@Observable
@MainActor
final class AudioReaction {
    private(set) var error: String?
    @ObservationIgnored private var current: DesktopOptions.AudioSource = .off
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var stream: SCStream?
    @ObservationIgnored private var meter = AudioMeter()

    func level(at date: Date) -> Double { meter.level(at: date) }

    func setSource(_ source: DesktopOptions.AudioSource) {
        guard source != current else { return }
        current = source
        error = nil
        task?.cancel()
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            self.engine = nil
        }
        if let stream {
            Task { try? await stream.stopCapture() }
            self.stream = nil
        }
        meter = AudioMeter()
        guard source != .off else { return }
        let meter = self.meter

        task = Task {
            do {
                switch source {
                case .off:
                    break
                case .microphone:
                    guard await AVCaptureDevice.requestAccess(for: .audio) else {
                        throw AudioError.missingPermission
                    }
                    try Task.checkCancellation()
                    let engine = AVAudioEngine()
                    let input = engine.inputNode
                    let format = input.outputFormat(forBus: 0)
                    guard format.sampleRate > 0, format.channelCount > 0 else { throw AudioError.noInput }
                    input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                        guard let channel = buffer.floatChannelData?.pointee else { return }
                        meter.record(channel, count: Int(buffer.frameLength))
                    }
                    do { try engine.start() } catch {
                        input.removeTap(onBus: 0)
                        throw error
                    }
                    self.engine = engine
                case .system:
                    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                    guard let display = content.displays.first else { throw AudioError.noInput }
                    try Task.checkCancellation()
                    let filter = SCContentFilter(display: display, excludingWindows: [])
                    let configuration = SCStreamConfiguration()
                    configuration.capturesAudio = true
                    configuration.excludesCurrentProcessAudio = true
                    configuration.channelCount = 1
                    configuration.width = 2
                    configuration.height = 2
                    let stream = SCStream(filter: filter, configuration: configuration, delegate: meter)
                    try stream.addStreamOutput(meter, type: .audio, sampleHandlerQueue: AudioMeter.queue)
                    try await stream.startCapture()
                    if Task.isCancelled {
                        try? await stream.stopCapture()
                        return
                    }
                    self.stream = stream
                }
            } catch {
                if !Task.isCancelled {
                    self.error = String(localized: "Dźwięk jest niedostępny: \(error.localizedDescription)")
                }
            }
        }
    }

    private enum AudioError: LocalizedError {
        case missingPermission, noInput

        var errorDescription: String? {
            switch self {
            case .missingPermission: String(localized: "Włącz dostęp do mikrofonu w ustawieniach macOS.")
            case .noInput: String(localized: "Brak aktywnego źródła dźwięku.")
            }
        }
    }
}

private final class AudioMeter: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    static let queue = DispatchQueue(label: "com.local.lumen.audio")
    private let lock = NSLock()
    private var sample = 0.0
    private var lastUpdate = Date.distantPast

    func level(at date: Date) -> Double {
        lock.withLock {
            let age = max(0, date.timeIntervalSince(lastUpdate))
            return sample * exp(-age * 5)
        }
    }

    func record(_ samples: UnsafePointer<Float>, count: Int) {
        guard count > 0 else { return }
        let squared = (0..<count).reduce(0.0) { total, index in
            let sample = Double(samples[index])
            return total + sample * sample
        }
        guard squared.isFinite else { return }
        let value = min(1, sqrt(squared / Double(count)) * 4)
        lock.withLock {
            sample = max(value, sample * 0.7)
            lastUpdate = Date()
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, let description = buffer.formatDescription,
              let format = CMAudioFormatDescriptionGetStreamBasicDescription(description),
              format.pointee.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.pointee.mBitsPerChannel == 32 else { return }
        _ = try? buffer.withAudioBufferList { list, _ in
            guard let channel = list.first, let data = channel.mData else { return }
            record(data.assumingMemoryBound(to: Float.self), count: Int(channel.mDataByteSize) / MemoryLayout<Float>.size)
        }
    }
}
