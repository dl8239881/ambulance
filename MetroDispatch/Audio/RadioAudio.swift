import AVFoundation
import UIKit

enum Haptics {
    static var enabled = true

    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard enabled else { return }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard enabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    static func selection() {
        guard enabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}

final class RadioAudio {
    static let shared = RadioAudio()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat?
    private var ready = false
    private var lastChirp = Date.distantPast

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        guard let format else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func prepare() {
        guard format != nil, !ready else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            player.play()
            ready = true
        } catch {
            ready = false
        }
    }

    func chirp() {
        let now = Date()
        guard now.timeIntervalSince(lastChirp) > 0.28 else { return }
        lastChirp = now
        prepare()
        guard ready, let format, let buffer = Self.buffer(format: format, tones: [(1900, 0, 0.03, 0.04), (2140, 0.02, 0.07, 0.09), (1680, 0.11, 0.055, 0.06)]) else { return }
        player.scheduleBuffer(buffer, completionHandler: nil)
    }

    func alert(priority: Priority) {
        prepare()
        let tones: [(Double, Double, Double, Double)]
        switch priority {
        case .p1:
            tones = [(740, 0, 0.12, 0.1), (980, 0.14, 0.12, 0.1), (740, 0.3, 0.16, 0.11)]
        case .p2:
            tones = [(880, 0, 0.1, 0.08), (660, 0.12, 0.14, 0.08)]
        default:
            tones = [(620, 0, 0.09, 0.06)]
        }
        guard ready, let format, let buffer = Self.buffer(format: format, tones: tones) else { return }
        player.scheduleBuffer(buffer, completionHandler: nil)
    }

    private static func buffer(format: AVAudioFormat, tones: [(Double, Double, Double, Double)]) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        guard rate > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * 0.55)) else { return nil }
        buffer.frameLength = buffer.frameCapacity
        guard let samples = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        for index in 0..<count { samples[index] = 0 }
        for tone in tones {
            let freq = tone.0
            let start = Int(tone.1 * rate)
            let length = Int(tone.2 * rate)
            let volume = Float(tone.3)
            guard start < count, length > 0 else { continue }
            let end = min(count, start + length)
            for frame in start..<end {
                let local = frame - start
                let envelope: Float
                if local < Int(0.012 * rate) {
                    envelope = Float(local) / Float(0.012 * rate)
                } else {
                    let remain = Float(end - frame) / Float(max(1, end - start))
                    envelope = max(0.05, remain)
                }
                let phase = 2 * Double.pi * freq * Double(frame) / rate
                samples[frame] += sin(Float(phase)) * volume * envelope
            }
        }
        return buffer
    }
}
