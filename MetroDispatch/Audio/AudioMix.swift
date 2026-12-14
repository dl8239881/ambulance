import AVFoundation

/// One shared session so alert tones, radio, push-to-talk and the panic tone mix with other apps.
/// `.ambient` follows the silent switch and does not duck or take over Spotify, Apple Music, or anything else.
enum AudioMix {
    private static var configured = false

    static func configure() {
        guard !configured else { return }
        configured = true
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            configured = false
        }
    }

    static func resumeAfterInterruption() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}
