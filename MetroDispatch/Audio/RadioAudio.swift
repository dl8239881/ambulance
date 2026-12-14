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
    private var holding = false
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

    /// Key-down click plus a quiet original carrier. Not a manufacturer tone.
    func keyDown() {
        prepare()
        guard ready, let format else { return }
        if holding {
            player.stop()
            player.play()
            holding = false
        }
        if let click = Self.buffer(format: format, tones: [(1040, 0, 0.03, 0.1)], noise: [(0, 0.028, 0.09)]) {
            player.scheduleBuffer(click, completionHandler: nil)
        }
        if let carrier = Self.buffer(format: format, tones: [(196, 0, 0.32, 0.03)]) {
            player.scheduleBuffer(carrier, at: nil, options: .loops, completionHandler: nil)
            holding = true
        }
    }

    func keyUp() {
        prepare()
        guard ready, let format else { return }
        if holding {
            player.stop()
            player.play()
            holding = false
        }
        if let end = Self.buffer(format: format, tones: [(640, 0, 0.04, 0.08), (410, 0.035, 0.05, 0.05)]) {
            player.scheduleBuffer(end, completionHandler: nil)
        }
    }

    /// Alternating original tones. Not a copied emergency-vehicle or radio-system alert.
    func panic() {
        prepare()
        guard ready, let format else { return }
        player.stop()
        player.play()
        holding = false
        var tones: [(Double, Double, Double, Double)] = []
        for index in 0..<8 {
            let start = Double(index) * 0.14
            let freq = index % 2 == 0 ? 560.0 : 840.0
            tones.append((freq, start, 0.12, 0.13))
        }
        if let buffer = Self.buffer(format: format, tones: tones) {
            player.scheduleBuffer(buffer, completionHandler: nil)
        }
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

    private static func buffer(format: AVAudioFormat, tones: [(Double, Double, Double, Double)], noise: [(Double, Double, Double)] = []) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let toneEnd = tones.map { $0.1 + $0.2 }.max() ?? 0
        let noiseEnd = noise.map { $0.0 + $0.1 }.max() ?? 0
        let seconds = max(0.12, min(2.6, max(toneEnd, noiseEnd) + 0.03))
        guard rate > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * seconds)) else { return nil }
        buffer.frameLength = buffer.frameCapacity
        guard let samples = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        for index in 0..<count { samples[index] = 0 }
        var seed: UInt32 = 0xA5C3
        for burst in noise {
            let start = Int(burst.0 * rate)
            let length = Int(burst.1 * rate)
            let volume = Float(burst.2)
            guard start < count, length > 0 else { continue }
            let end = min(count, start + length)
            for frame in start..<end {
                seed = seed &* 1664525 &+ 1013904223
                let unit = Float(Int(seed % 2000)) / 1000 - 1
                let local = frame - start
                let envelope = Float(end - frame) / Float(max(1, end - start))
                let attack = min(1, Float(local) / Float(max(1, Int(0.004 * rate))))
                samples[frame] += unit * volume * envelope * attack
            }
        }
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
