import AVFoundation
import Foundation

@MainActor
final class ProceduralAudioService: FeedbackAudioHandling {
    private(set) var isEnabled: Bool
    private var isEngineConfigured = false
    private var isAudioUnavailable = false

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let format: AVAudioFormat?
    private let buffers: [FeedbackEvent: AVAudioPCMBuffer]
    private var interruptionObserver: (any NSObjectProtocol)?

    init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
        let monoFormat = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        self.format = monoFormat
        self.buffers = monoFormat.map { Self.synthesizeAllBuffers(format: $0) } ?? [:]
        observeInterruptions()
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled {
            playerNode.stop()
            if engine.isRunning {
                engine.pause()
            }
        }
    }

    func play(event: FeedbackEvent) {
        guard isEnabled, !isAudioUnavailable, let buffer = buffers[event] else {
            return
        }
        guard ensureEngineStarted() else {
            return
        }

        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    private func ensureEngineStarted() -> Bool {
        if engine.isRunning {
            return true
        }
        guard let format else {
            isAudioUnavailable = true
            return false
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])

            if !isEngineConfigured {
                engine.attach(playerNode)
                engine.connect(playerNode, to: engine.mainMixerNode, format: format)
                engine.mainMixerNode.outputVolume = 0.28
                isEngineConfigured = true
            }

            try engine.start()
            return true
        } catch {
            // Audio hardware can be unavailable in Simulator/headless environments; degrade silently.
            isAudioUnavailable = true
            return false
        }
    }

    private func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let rawOptions = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleInterruption(rawType: rawType, rawOptions: rawOptions)
            }
        }
    }

    private func handleInterruption(rawType: UInt?, rawOptions: UInt?) {
        guard let rawType, let type = AVAudioSession.InterruptionType(rawValue: rawType) else {
            return
        }

        switch type {
        case .began:
            playerNode.stop()
            if engine.isRunning {
                engine.pause()
            }
        case .ended:
            if let rawOptions {
                let options = AVAudioSession.InterruptionOptions(rawValue: rawOptions)
                if options.contains(.shouldResume) {
                    isAudioUnavailable = false
                }
            }
        @unknown default:
            break
        }
    }

    // MARK: - Procedural Synthesis

    private struct TonePartial: Sendable {
        let frequency: Double
        let startTime: Double
        let duration: Double
        let amplitude: Float
    }

    private static func synthesizeAllBuffers(format: AVAudioFormat) -> [FeedbackEvent: AVAudioPCMBuffer] {
        var result: [FeedbackEvent: AVAudioPCMBuffer] = [:]

        result[.sliderStep] = makeToneBuffer(
            format: format,
            totalDuration: 0.022,
            partials: [
                TonePartial(frequency: 1180, startTime: 0.0, duration: 0.018, amplitude: 0.16),
                TonePartial(frequency: 1760, startTime: 0.0, duration: 0.012, amplitude: 0.07)
            ]
        )

        result[.keypadKey] = makeToneBuffer(
            format: format,
            totalDuration: 0.024,
            partials: [
                TonePartial(frequency: 960, startTime: 0.0, duration: 0.020, amplitude: 0.14),
                TonePartial(frequency: 1440, startTime: 0.0, duration: 0.014, amplitude: 0.06)
            ]
        )

        result[.slotSelect] = makeToneBuffer(
            format: format,
            totalDuration: 0.032,
            partials: [
                TonePartial(frequency: 740, startTime: 0.0, duration: 0.028, amplitude: 0.18),
                TonePartial(frequency: 1110, startTime: 0.0, duration: 0.020, amplitude: 0.08)
            ]
        )

        result[.partAssign] = makeToneBuffer(
            format: format,
            totalDuration: 0.055,
            partials: [
                TonePartial(frequency: 523.25, startTime: 0.0, duration: 0.038, amplitude: 0.16),
                TonePartial(frequency: 784.00, startTime: 0.012, duration: 0.040, amplitude: 0.14)
            ]
        )

        result[.hintReveal] = makeToneBuffer(
            format: format,
            totalDuration: 0.16,
            partials: [
                TonePartial(frequency: 587.33, startTime: 0.0, duration: 0.15, amplitude: 0.14),
                TonePartial(frequency: 880.00, startTime: 0.02, duration: 0.13, amplitude: 0.10)
            ]
        )

        result[.diagnosticWarning] = makeToneBuffer(
            format: format,
            totalDuration: 0.15,
            partials: [
                TonePartial(frequency: 277.18, startTime: 0.0, duration: 0.13, amplitude: 0.18),
                TonePartial(frequency: 246.94, startTime: 0.03, duration: 0.12, amplitude: 0.12)
            ]
        )

        result[.elevatorAscend] = makeToneBuffer(
            format: format,
            totalDuration: 0.22,
            partials: [
                TonePartial(frequency: 220.00, startTime: 0.0, duration: 0.18, amplitude: 0.15),
                TonePartial(frequency: 329.63, startTime: 0.035, duration: 0.17, amplitude: 0.13),
                TonePartial(frequency: 440.00, startTime: 0.070, duration: 0.15, amplitude: 0.10)
            ]
        )

        result[.elevatorReturn] = makeToneBuffer(
            format: format,
            totalDuration: 0.20,
            partials: [
                TonePartial(frequency: 392.00, startTime: 0.0, duration: 0.15, amplitude: 0.14),
                TonePartial(frequency: 293.66, startTime: 0.045, duration: 0.15, amplitude: 0.14)
            ]
        )

        result[.challengeCleared] = makeToneBuffer(
            format: format,
            totalDuration: 0.34,
            partials: [
                TonePartial(frequency: 523.25, startTime: 0.0, duration: 0.22, amplitude: 0.15),
                TonePartial(frequency: 659.25, startTime: 0.06, duration: 0.24, amplitude: 0.14),
                TonePartial(frequency: 783.99, startTime: 0.12, duration: 0.22, amplitude: 0.14)
            ]
        )

        result[.workshopCompleted] = makeToneBuffer(
            format: format,
            totalDuration: 0.54,
            partials: [
                TonePartial(frequency: 392.00, startTime: 0.0, duration: 0.36, amplitude: 0.14),
                TonePartial(frequency: 493.88, startTime: 0.07, duration: 0.36, amplitude: 0.13),
                TonePartial(frequency: 587.33, startTime: 0.14, duration: 0.38, amplitude: 0.13),
                TonePartial(frequency: 783.99, startTime: 0.22, duration: 0.32, amplitude: 0.15)
            ]
        )

        return result
    }

    private static func makeToneBuffer(
        format: AVAudioFormat,
        totalDuration: Double,
        partials: [TonePartial]
    ) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(max(1, Int((sampleRate * totalDuration).rounded())))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            var sample: Float = 0

            for partial in partials {
                let localT = t - partial.startTime
                guard localT >= 0 && localT <= partial.duration else { continue }
                let attack = min(1.0, localT / 0.004)
                let decayProgress = localT / max(0.001, partial.duration)
                let envelope = Float(attack * exp(-4.2 * decayProgress))
                let fundamental = sin(2.0 * .pi * partial.frequency * localT)
                let softHarmonic = 0.18 * sin(4.0 * .pi * partial.frequency * localT)
                sample += partial.amplitude * envelope * Float(fundamental + softHarmonic)
            }

            channelData[frame] = max(-0.85, min(0.85, sample))
        }

        return buffer
    }
}
