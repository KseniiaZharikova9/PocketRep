import AudioToolbox
import Foundation

/// The end of a rest while the app is open. The system stays silent then, because it shows no alert over an open app.
@MainActor
protocol RestSoundPlaying {
    func play()
}

/// A short system sound: music goes on, and the silent switch is respected.
@MainActor
final class RestSoundService: RestSoundPlaying {
    private lazy var sound: SystemSoundID? = {
        guard let url = Bundle.main.url(forResource: ResourceNames.restIsOverSound, withExtension: ResourceNames.soundExtension) else {
            return nil
        }
        var id = SystemSoundID()
        return AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError ? id : nil
    }()

    func play() { if let sound { AudioServicesPlaySystemSound(sound) } }
}
