import AVFoundation
import Combine
import SwiftUI

/// One of the record sounds the listener can pick, each a seamless loop of a
/// real record's surface noise (CC0 recordings from Freesound, prepared for
/// the Saga app).
enum VinylSound: String, CaseIterable, Identifiable {
    case warm, dusty, bright, worn, light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .warm: String(localized: "Warm", comment: "A record sound")
        case .dusty: String(localized: "Dusty", comment: "A record sound")
        case .bright: String(localized: "Bright", comment: "A record sound")
        case .worn: String(localized: "Worn", comment: "A record sound")
        case .light: String(localized: "Faint", comment: "A record sound")
        }
    }

    var detail: String {
        switch self {
        case .warm: String(localized: "Soft crackle, a well-kept record")
        case .dusty: String(localized: "Dense, even crackle")
        case .bright: String(localized: "Fine, crisp ticks")
        case .worn: String(localized: "The hiss of a much-played record")
        case .light: String(localized: "The odd click, barely there")
        }
    }

    fileprivate var resource: String {
        switch self {
        case .warm: "VinylWarm"
        case .dusty: "VinylDusty"
        case .bright: "VinylBright"
        case .worn: "VinylWorn"
        case .light: "VinylLight"
        }
    }
}

/// The record's surface noise under the lecture while it plays, for the
/// turntable's mood: the needle landing as the lecture starts, then a quiet
/// loop of the chosen sound. They play on their own players, so they never
/// touch the lecture's audio path.
///
/// They follow the lecture's sound, not the play button: whatever stops it —
/// pause, the sleep timer, a call, headphones pulled, the end, an error,
/// another app — stops them, and so does the lecture waiting on the network,
/// when it says it's playing but is silent.
@MainActor
final class VinylAmbience: ObservableObject {
    static let shared = VinylAmbience()

    @Published var isOn: Bool {
        didSet { defaults.set(isOn, forKey: Keys.on); update() }
    }
    @Published var sound: VinylSound {
        didSet {
            defaults.set(sound.rawValue, forKey: Keys.sound)
            guard sound != oldValue else { return }
            loop?.stop(); loop = nil
            update()
        }
    }
    /// 0…1, as the listener sets it; heard at once, saved by `saveVolume()`.
    @Published var volume: Double {
        didSet {
            loop?.volume = level
            preview?.volume = level
        }
    }
    @Published var needleDrop: Bool {
        didSet { defaults.set(needleDrop, forKey: Keys.needle) }
    }

    private enum Keys {
        static let on = "vinyl.crackle", sound = "vinyl.sound", volume = "vinyl.volume", needle = "vinyl.needle"
    }
    private let defaults = UserDefaults.standard
    /// The slider's top end: loud enough to hear between sentences, never
    /// over a voice.
    private var level: Float { Float(volume) * 0.7 }

    private var loop: AVAudioPlayer?
    private var needle: AVAudioPlayer?
    private var preview: AVAudioPlayer?
    private var previewEnd: Task<Void, Never>?
    private var playing: AnyCancellable?
    private var mediaReset: NSObjectProtocol?
    /// The lecture is actually sounding: playing, not waiting for audio.
    private var lectureAudible = false
    /// The needle lands only when the lecture starts after a pause, not when
    /// its sound comes back after a stall.
    private var needleArmed = true

    private init() {
        isOn = defaults.bool(forKey: Keys.on)
        sound = defaults.string(forKey: Keys.sound).flatMap(VinylSound.init) ?? .warm
        volume = defaults.object(forKey: Keys.volume) as? Double ?? 0.5
        needleDrop = defaults.object(forKey: Keys.needle) as? Bool ?? true
        let lecture = AudioPlayer.shared
        playing = lecture.$isPlaying.combineLatest(lecture.$isBuffering)
            .sink { [weak self] playing, buffering in
                // Published values arrive before the properties change; act on them.
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if !playing { self.needleArmed = true }
                    self.lectureAudible = playing && !buffering
                    self.update()
                }
            }
        // The media server restarted: these players are dead; make new ones.
        mediaReset = NotificationCenter.default.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.previewEnd?.cancel()
                self.loop = nil
                self.needle = nil
                self.preview = nil
                self.update()
            }
        }
    }

    /// Keeps the volume once the slider is let go, not on every step of it.
    func saveVolume() { defaults.set(volume, forKey: Keys.volume) }

    /// A few seconds of a sound, so the listener can hear it while choosing.
    /// While the lecture plays with the sound on, the choice is heard in place.
    func audition(_ sound: VinylSound) {
        self.sound = sound
        guard !(isOn && lectureAudible) else { return }
        previewEnd?.cancel()
        preview?.stop()
        preview = Self.player(sound.resource)
        guard let preview else { return }
        preview.volume = 0
        preview.play()
        preview.setVolume(max(level, 0.15), fadeDuration: 0.3)
        previewEnd = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            preview.setVolume(0, fadeDuration: 0.6)
            try? await Task.sleep(for: .milliseconds(650))
            preview.stop()
        }
    }

    private func update() {
        let wanted = isOn && lectureAudible
        if wanted {
            preview?.stop()
            if loop == nil {
                loop = Self.player(sound.resource)
                loop?.numberOfLoops = -1
            }
            if needle == nil { needle = Self.player("VinylNeedle") }
            guard let loop, !loop.isPlaying else { return }
            // The stylus lands, then the groove's crackle fades up under it.
            if needleDrop, needleArmed {
                needle?.currentTime = 0
                needle?.volume = level
                needle?.play()
            }
            needleArmed = false
            loop.volume = 0
            loop.play()
            loop.setVolume(level, fadeDuration: 0.9)
        } else if let loop, loop.isPlaying {
            needle?.stop()
            loop.setVolume(0, fadeDuration: 0.15)
            Task {
                try? await Task.sleep(for: .milliseconds(160))
                if !(self.isOn && self.lectureAudible) { loop.pause() }
            }
        }
    }

    private static func player(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.prepareToPlay()
        return player
    }
}

struct VinylSoundRoute: Hashable {}

/// Settings → Vinyl Sound: on or off, which record, how loud, and whether
/// the needle is heard landing. Choosing a sound plays a few seconds of it.
struct VinylSoundView: View {
    @ObservedObject private var vinyl = VinylAmbience.shared

    var body: some View {
        GroupedList {
            GroupedSection(footer: String(localized: "Plays quietly under the lecture while it plays, and pauses with it.")) {
                Toggle("Vinyl Sound", isOn: $vinyl.isOn)
            }
            GroupedSection(String(localized: "Record"), footer: String(localized: "Tap a sound to hear it.")) {
                ForEach(VinylSound.allCases) { sound in
                    CheckmarkRow(title: sound.title, detail: sound.detail,
                                 isSelected: vinyl.sound == sound) { vinyl.audition(sound) }
                }
            }
            GroupedSection(String(localized: "Volume")) {
                HStack(spacing: 12) {
                    Image(systemName: "speaker.fill").foregroundStyle(Palette.secondaryText)
                    ChromeSlider(value: vinyl.volume,
                                 onChange: { vinyl.volume = $0 },
                                 onEditingChanged: { if !$0 { vinyl.saveVolume() } })
                        .frame(height: 28)
                        .accessibilityElement()
                        .accessibilityLabel("Volume")
                        .accessibilityValue("\(Int(vinyl.volume * 100))%")
                        .accessibilityAdjustableAction { direction in
                            vinyl.volume = min(max(vinyl.volume + (direction == .increment ? 0.1 : -0.1), 0), 1)
                            vinyl.saveVolume()
                        }
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(Palette.secondaryText)
                }
                .padding(.vertical, 8)
            }
            GroupedSection(footer: String(localized: "The needle is heard landing on the record when the lecture starts.")) {
                Toggle("Needle Drop", isOn: $vinyl.needleDrop)
            }
        }
        .navigationTitle("Vinyl Sound")
        .navigationBarTitleDisplayMode(.inline)
    }
}
