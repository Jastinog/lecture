import SwiftUI
import AVKit

/// A small animated equalizer — the universal "sound is playing right now" cue.
/// The bars oscillate while `isPlaying`; when paused they settle to a short, even
/// resting height so the control still reads as an audio marker. The perpetual
/// motion comes from a single `repeatForever(autoreverses:)` animation, so there's
/// no timer: one state flip drives the oscillation forever, and flipping it back
/// stops it. Bars use distinct durations so they fall out of sync like a real meter.
struct EqualizerBars: View {
    var isPlaying: Bool
    var color: Color = Palette.accent

    private let specs: [(min: CGFloat, max: CGFloat, duration: Double)] = [
        (0.30, 0.85, 0.52), (0.55, 1.00, 0.70), (0.25, 0.70, 0.44), (0.45, 0.95, 0.62),
    ]
    @State private var animating = false

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(specs.indices, id: \.self) { i in
                Capsule()
                    .fill(color)
                    .frame(width: 2.5, height: height * (animating ? specs[i].max : specs[i].min))
                    .animation(
                        isPlaying
                            ? .easeInOut(duration: specs[i].duration).repeatForever(autoreverses: true)
                            : .easeInOut(duration: 0.25),
                        value: animating)
            }
        }
        .frame(width: 16, height: height)
        // `animating` mirrors `isPlaying`; the change is what the per-bar animations
        // above key on, so toggling it starts (repeatForever) or stops the meter.
        .onChange(of: isPlaying, initial: true) { _, playing in animating = playing }
    }

    private let height: CGFloat = 15
}

/// Destinations pushed inside the Now Playing screen. Chapters and the sleep timer
/// are full screens of their own (with a back button), never sheets or menus.
enum PlayerRoute: Hashable {
    case sleepTimer, speed
    case editBookmark(UUID)
}

/// One of the screens Now Playing pushes. `done` returns to the player; `push`
/// opens a further player screen (a bookmark's editor).
struct PlayerRouteView: View {
    let route: PlayerRoute
    let done: () -> Void
    let push: (PlayerRoute) -> Void
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        // Re-inject the player into pushed screens: on iOS 26 an environment
        // object set on a stack doesn't reach its `navigationDestination` views
        // (see `LibraryDestinations`).
        Group {
            switch route {
            case .sleepTimer: SleepTimerView(onDone: done)
            case .speed: SpeedView(onDone: done)
            case .editBookmark(let id): BookmarkEditView(id: id)
            }
        }
        .environmentObject(player)
        .classicBackButton()
        .hidesTabBar()
    }
}

/// The Now Playing screen: a turntable on the topic's blurred cover, the
/// lecture's title heavy under it, the scrubber, the transport around the
/// white play disc, and one row of tools — speed, sleep timer, the record's
/// noise and where the sound goes.
///
/// It's pushed onto the tab's stack like any page; the list button turns the
/// cover to the topic's lectures and bookmarks.
struct NowPlayingView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onClose: () -> Void

    /// Brief "saved" confirmation after adding a bookmark.
    @State private var bookmarkAdded = false
    /// The cover turned over to the lectures and bookmarks.
    @State private var showingChapters = false
    @EnvironmentObject private var router: NavRouter
    @StateObject private var tint = CoverTint()

    var body: some View {
        main
            .toolbar(.hidden, for: .navigationBar)
            // The bar is hidden; this names the back button of the screens it pushes.
            .navigationTitle("Player")
            .hidesTabBar()
            .onChange(of: player.topic?.id) { showingChapters = false }
            .onChange(of: player.topic?.coverURL, initial: true) { _, url in tint.load(url) }
    }

    private var main: some View {
        VStack(spacing: 0) {
            header
            if showingChapters {
                PlayerListSide(push: { router.push($0) }) {
                    withAnimation(.easeInOut(duration: 0.3)) { showingChapters = false }
                }
                .transition(.opacity)
            } else {
                artwork
                    .transition(.opacity)
                titleBlock
                    .padding(.top, 18)
                    .padding(.horizontal, 24)
            }
            PlayerScrubber(clock: player.clock, chapterKey: chapterKey, seek: player.seek)
                .padding(.horizontal, 24)
                .padding(.top, showingChapters ? 12 : 18)
            transport
                .padding(.horizontal, 20)
                .padding(.top, 6)
            toolsRow
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        // The stack keeps room for the tab bar even here; take it back and
        // keep clear of the home indicator only.
        .padding(.bottom, Self.homeIndicator)
        .ignoresSafeArea(.container, edges: .bottom)
        .background {
            CoverBlur(url: player.topic?.coverURL, color: tint.color)
                // A pale cover blurs to a pale sky; shade the top so the
                // header and the status bar stay readable on it.
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 220)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
        }
    }

    /// The window's own bottom inset (the home indicator).
    @MainActor private static var homeIndicator: CGFloat {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return window?.safeAreaInsets.bottom ?? 0
    }

    /// Identifies the playing chapter, so the scrubber drops a half-finished drag
    /// when the chapter changes under it.
    private var chapterKey: String { "\(player.topic?.id ?? 0)-\(player.currentIndex)" }

    // MARK: Header

    /// Down on the left, the list on the right, and where in the topic the
    /// lecture is — in small capitals over the topic — between them.
    private var header: some View {
        HStack {
            BackBarButton(title: String(localized: "Back"), action: onClose)
                .accessibilityLabel("Close Player")
            Spacer(minLength: 8)
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    if player.isBuffering {
                        ProgressView().controlSize(.mini).tint(Palette.text)
                    } else if player.isPlaying {
                        EqualizerBars(isPlaying: true, color: Palette.text.opacity(0.7))
                            .scaleEffect(0.7).frame(width: 12, height: 11)
                    }
                    Text(statusText.uppercased())
                        .contentTransition(.identity)
                }
                .font(.app(.caption, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Palette.text.opacity(0.7))
                Text(player.topic?.title ?? "")
                    .font(.app(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.text)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            Button {
                withAnimation(.easeInOut(duration: 0.3)) { showingChapters.toggle() }
            } label: {
                Image(systemName: showingChapters ? "record.circle" : "list.bullet")
            }
            .buttonStyle(CircleButtonStyle(size: 44))
            // Enabled even for a one-lecture topic: the list also holds its bookmarks.
            .disabled(player.topic == nil)
            .accessibilityLabel(showingChapters ? "Turntable" : "Lectures and Bookmarks")
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    /// Room kept for the bar's buttons either side of the centred title.
    private static let barSide: CGFloat = 92

    private var statusText: String {
        if player.isBuffering { return String(localized: "Loading…") }
        let count = player.topic?.lectures.count ?? 0
        if count > 1 { return String(localized: "\(player.currentIndex + 1) of \(count)") }
        return player.isPlaying ? String(localized: "Now Playing") : String(localized: "Paused")
    }

    // MARK: Artwork

    /// The turntable, the record centred, as large as the room left allows. Turning the record
    /// scrubs; a tap plays or pauses.
    private var artwork: some View {
        GeometryReader { geo in
            // The record stands in the middle of the screen, sized so the arm
            // still fits on its right.
            let diameter = min((geo.size.width - 24) / (2 * Turntable.halfReach),
                               geo.size.height / Turntable.height) * 2
            Turntable(glow: tint.color, diameter: diameter,
                      isPlaying: player.isPlaying, clock: player.clock,
                      seek: player.seek, togglePlay: player.togglePlayPause)
                .offset(x: Turntable.centreShift * diameter / 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 160)
        .padding(.top, 8)
    }

    /// The lecture's title, heavy, the lecturer under it and the year and
    /// place on a line of their own; the bookmark key beside them.
    private var titleBlock: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(player.currentLecture?.displayTitle(at: player.currentIndex) ?? "")
                    .font(.app(.title2, weight: .heavy))
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if let lecturer = player.topic?.lecturer, !lecturer.isEmpty {
                    Text(lecturer)
                        .font(.app(.body))
                        .foregroundStyle(Palette.text.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                if !lectureFacts.isEmpty {
                    Text(lectureFacts)
                        .font(.app(.footnote, weight: .medium))
                        .foregroundStyle(Palette.text.opacity(0.5))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: addBookmark) {
                Image(systemName: bookmarkAdded ? "bookmark.fill" : "bookmark")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(CircleButtonStyle(size: 44, fill: .white.opacity(0.12)))
            .disabled(player.topic == nil)
            .accessibilityLabel(bookmarkAdded ? "Bookmark Saved" : "Add Bookmark")
        }
    }

    /// "1973 · London".
    private var lectureFacts: String {
        let parts = [player.currentLecture?.year.map(String.init), player.currentLecture?.event]
        return parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: Controls

    private var transport: some View {
        HStack {
            skipButton(forward: false)
            Spacer(minLength: 0)
            glyphButton("backward.end.fill", size: 22, label: String(localized: "Previous Lecture"), action: player.previous)
            Spacer(minLength: 0)
            Button(action: player.togglePlayPause) {
                ZStack {
                    Circle().fill(Palette.text)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.ui(30))
                        .foregroundStyle(Palette.background)
                        .contentTransition(.symbolEffect(.replace))
                        .offset(x: player.isPlaying ? 0 : 2)
                }
                .frame(width: 78, height: 78)
                .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(player.isPlaying ? String(localized: "Pause") : String(localized: "Play"))
            Spacer(minLength: 0)
            glyphButton("forward.end.fill", size: 22, label: String(localized: "Next Lecture"), action: player.next)
                .disabled(player.currentIndex + 1 >= (player.topic?.lectures.count ?? 0))
            Spacer(minLength: 0)
            skipButton(forward: true)
        }
        .frame(height: 96)
    }

    /// Back or forward by the seconds set in Settings.
    private func skipButton(forward: Bool) -> some View {
        let seconds = Int(forward ? player.skipForward : player.skipBack)
        let base = forward ? "goforward" : "gobackward"
        let name = [5, 10, 15, 30, 45, 60, 75, 90].contains(seconds) ? "\(base).\(seconds)" : base
        return Button { player.skip(forward: forward) } label: {
            Image(systemName: name)
                .font(.ui(26, weight: .medium))
                .foregroundStyle(Palette.text)
                .frame(width: 52, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(player.skipLabel(forward: forward))
    }

    private func glyphButton(_ name: String, size: CGFloat, label: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.ui(size, weight: .medium))
                .foregroundStyle(Palette.text)
                .frame(width: 48, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    /// Speed, the sleep timer and the record's noise as pills, and the audio
    /// route. Each pill opens its screen (the vinyl one switches the noise).
    private var toolsRow: some View {
        HStack(spacing: 8) {
            NavigationLink(value: PlayerRoute.speed) {
                Text(AudioPlayer.rateLabel(player.rate))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(player.hasTopicRate ? Palette.accent : Palette.text)
            }
            .buttonStyle(ToolPillStyle())
            .accessibilityLabel("Speed \(AudioPlayer.rateLabel(player.rate))")
            .accessibilityHint(player.hasTopicRate ? "This topic’s own speed" : "")
            NavigationLink(value: PlayerRoute.sleepTimer) {
                SleepTimerLabel(clock: player.clock, mode: player.sleepMode)
            }
            .buttonStyle(ToolPillStyle())
            VinylToolCell()
            Spacer(minLength: 0)
            RoutePicker()
                .frame(width: 40, height: 40)
                .background(Circle().fill(.white.opacity(0.12)))
        }
        .animation(.snappy, value: player.rate)
    }

    private func addBookmark() {
        guard let topic = player.topic else { return }
        BookmarkStore.shared.add(Bookmark(
            topicID: topic.id, index: player.currentIndex, time: player.clock.currentTime,
            chapterTitle: player.currentLecture?.displayTitle(at: player.currentIndex) ?? "",
            lectureID: player.currentLecture?.id))
        bookmarkAdded = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            bookmarkAdded = false
        }
    }
}

/// The record's surface noise on or off, lit while it's on.
private struct VinylToolCell: View {
    @ObservedObject private var vinyl = VinylAmbience.shared

    var body: some View {
        Button { vinyl.isOn.toggle() } label: {
            Text("Vinyl").foregroundStyle(vinyl.isOn ? Palette.accent : Palette.text)
        }
        .buttonStyle(ToolPillStyle())
        .accessibilityLabel("Vinyl Sound")
        .accessibilityValue(vinyl.isOn ? "On" : "Off")
    }
}

/// The player's tool pills.
private struct ToolPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.subheadline, weight: .bold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Capsule().fill(.white.opacity(configuration.isPressed ? 0.2 : 0.12)))
    }
}

/// The system's audio-route button (AirPlay, Bluetooth, the speaker), in gold.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = UIColor(Palette.text)
        view.activeTintColor = UIColor(Palette.accent)
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

/// The scrubber: the thin gold line with its knob, elapsed time under its
/// left end and the time left (or the lecture's length) under its right.
/// Observes only the `PlaybackClock`, so the twice-a-second position tick
/// redraws just this, not the player. Holds its own scrubbing state so
/// dragging the knob doesn't fight the live time.
private struct PlayerScrubber: View {
    @ObservedObject var clock: PlaybackClock
    let chapterKey: String
    let seek: (Double) -> Void

    @State private var isScrubbing = false
    @State private var scrubTime: Double = 0
    /// Right-hand label shows the chapter's time left instead of its length.
    /// Tapping the label flips it; the choice is remembered.
    @AppStorage("lecture.showRemaining") private var showRemaining = true

    var body: some View {
        VStack(spacing: 2) {
            ChromeSlider(
                value: position,
                range: 0...max(clock.duration, 1),
                style: .nowPlaying,
                onChange: { scrubTime = $0 },
                onEditingChanged: { editing in
                    if editing {
                        scrubTime = clock.currentTime
                        isScrubbing = true
                    } else {
                        // A chapter change mid-drag ended the scrub; don't
                        // carry its position into the new chapter.
                        if isScrubbing { seek(scrubTime) }
                        isScrubbing = false
                    }
                })
                .accessibilityElement()
                .accessibilityLabel("Position in Lecture")
                .accessibilityValue(formatTime(position))
                .accessibilityAdjustableAction { direction in
                    let step: Double = direction == .increment ? 15 : -15
                    seek(min(max(clock.currentTime + step, 0), clock.duration))
                }
            HStack {
                Text(formatTime(position))
                Spacer()
                Button { showRemaining.toggle() } label: {
                    Text(showRemaining
                         ? "−\(formatTime(max(clock.duration - position, 0)))"
                         : formatTime(clock.duration))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Switches between the lecture’s length and the time left")
            }
            .font(.app(.caption, weight: .semibold).monospacedDigit())
            .foregroundStyle(Palette.text.opacity(0.65))
        }
        // A drag in progress belongs to the chapter it started on.
        .onChange(of: chapterKey) { isScrubbing = false }
    }

    private var position: Double { isScrubbing ? scrubTime : clock.currentTime }
}

/// The sleep-timer key's word, blue while a timer runs (opens the sleep-timer
/// screen). Observes the clock
/// so the minutes countdown updates live; `mode` is passed in (it changes only when
/// the user picks a timer).
private struct SleepTimerLabel: View {
    @ObservedObject var clock: PlaybackClock
    let mode: SleepMode

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: mode == .off ? "moon.zzz" : "moon.zzz.fill")
            if mode != .off {
                Text(label).monospacedDigit()
            }
        }
        .foregroundStyle(mode == .off ? Palette.text : Palette.accent)
        .accessibilityLabel(mode == .off ? "Sleep Timer" : "Sleep Timer: \(label)")
    }

    private var label: String {
        switch mode {
        case .off: return "—"
        case .minutes where clock.sleepRemaining != nil:
            return formatTime(clock.sleepRemaining ?? 0)
        case .endOfChapter: return String(localized: "Lecture", comment: "The sleep timer key, set to the end of the lecture")
        default: return mode.title
        }
    }
}

/// Sleep-timer screen, pushed from Now Playing. Picking an option applies it and
/// returns to the player.
struct SleepTimerView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onDone: () -> Void

    private let options: [SleepMode] = [.off, .minutes(15), .minutes(30), .minutes(45),
                                        .minutes(60), .endOfChapter]

    var body: some View {
        GroupedList {
            GroupedSection {
                ForEach(options) { mode in
                    CheckmarkRow(title: mode.longTitle, isSelected: mode == player.sleepMode) {
                        player.setSleep(mode)
                        onDone()
                    }
                }
            }
            SleepRemainingFooter(clock: player.clock, mode: player.sleepMode)
        }
        .navigationTitle("Sleep Timer")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Live countdown under the sleep options while a minutes timer runs.
private struct SleepRemainingFooter: View {
    @ObservedObject var clock: PlaybackClock
    let mode: SleepMode

    var body: some View {
        GroupFooter(text)
            .padding(.horizontal, GroupedMetrics.rowInset)
            .frame(maxWidth: .infinity)
    }

    private var text: String {
        if case .minutes = mode, let r = clock.sleepRemaining {
            return String(localized: "Pausing in \(formatTime(r)). The sound fades out at the end.") + Self.shakeHint
        } else if mode == .endOfChapter {
            return String(localized: "Playback fades out at the end of this lecture.")
        }
        return String(localized: "The sound fades out before it pauses.") + Self.shakeHint
    }

    private static var shakeHint: String {
        " " + String(localized: "Shake the phone to add 10 minutes, or within 2 minutes of the pause to resume.")
    }
}

/// The other side of the cover: "Lectures" or "Bookmarks", over the list it picks.
private struct PlayerListSide: View {
    enum Side: Hashable { case chapters, bookmarks }

    let push: (PlayerRoute) -> Void
    let onDone: () -> Void

    @EnvironmentObject private var player: AudioPlayer
    @ObservedObject private var store = BookmarkStore.shared
    @State private var side = Side.chapters

    var body: some View {
        VStack(spacing: 0) {
            ClassicSegmentedControl(options: [(.chapters, String(localized: "Lectures")), (.bookmarks, bookmarksTitle)],
                                    selection: $side)
                .padding(.horizontal, RowMetrics.margin)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
            switch side {
            case .chapters: LecturesListView(onDone: onDone)
            case .bookmarks: BookmarksView(onDone: onDone, onEdit: { push(.editBookmark($0)) })
            }
        }
    }

    private var bookmarksTitle: String {
        let count = player.topic.map { store.bookmarks(for: $0.id).count } ?? 0
        return count == 0 ? String(localized: "Bookmarks") : String(localized: "Bookmarks (\(count))")
    }
}

/// The playing topic's chapters on the back of the artwork, as Music listed an
/// album's lectures: the number, or the blue speaker on the one playing; the title;
/// the length. Opens at the playing chapter; picking one plays it and turns back.
struct LecturesListView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onDone: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(Array((player.topic?.lectures ?? []).enumerated()), id: \.element.id) { index, lecture in
                    let current = index == player.currentIndex
                    RowButton(action: {
                        if current { player.play() } else { player.play(index: index) }
                        onDone()
                    }) {
                        HStack(spacing: 10) {
                            LectureNumber(index: index, isCurrent: current)
                            Text(lecture.displayTitle(at: index))
                                .font(.rowTitle)
                                .rowForeground(current ? Palette.accent : Palette.text)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(formatTime(lecture.duration))
                                .font(.rowDetail)
                                .rowForeground(Palette.secondaryText)
                        }
                        .frame(minHeight: 44)
                    }
                    .id(index)
                    .trackRow(index)
                    .plainRow()
                }
            }
            .listStyle(.plain)
            .plainBackground()
            .onAppear { proxy.scrollTo(player.currentIndex, anchor: .center) }
        }
    }
}

/// The speed in 0.05 steps: − and + either side of the value, centred.
private struct SpeedStepper: View {
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        HStack(spacing: 0) {
            step("minus", by: -1, label: "Slower")
                .disabled(player.rate <= RateTopic.range.lowerBound)
            Text(AudioPlayer.rateLabel(player.rate))
                .font(.app(.title2, weight: .heavy).monospacedDigit())
                .contentTransition(.numericText())
                .foregroundStyle(player.hasTopicRate ? Palette.accent : Palette.text)
                .frame(maxWidth: .infinity)
            step("plus", by: 1, label: "Faster")
                .disabled(player.rate >= RateTopic.range.upperBound)
        }
        .animation(.snappy, value: player.rate)
        .frame(minHeight: 56)
    }

    private func step(_ glyph: String, by direction: Int, label: LocalizedStringKey) -> some View {
        Button { player.stepRate(direction) } label: {
            Image(systemName: glyph)
        }
        .buttonStyle(CircleButtonStyle(size: 44))
        .accessibilityLabel(label)
    }
}

/// Speed screen, pushed from Now Playing: presets for this topic plus a way back to
/// the default. Picking applies and returns to the player.
struct SpeedView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onDone: () -> Void

    var body: some View {
        GroupedList {
            GroupedSection(footer: String(localized: "Each topic remembers its speed.")) {
                SpeedStepper()
            }
            GroupedSection {
                ForEach(AudioPlayer.ratePresets, id: \.self) { r in
                    CheckmarkRow(title: AudioPlayer.rateLabel(r), isSelected: r == player.rate) {
                        player.setRate(r)
                        onDone()
                    }
                }
            }
            if player.hasTopicRate {
                GroupedSection {
                    RowButton(action: {
                        player.resetTopicRate()
                        onDone()
                    }) {
                        Text("Default (\(AudioPlayer.rateLabel(player.defaultRate)))")
                            .font(.groupedLabel)
                            .rowForeground(Palette.text)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .navigationTitle("Speed")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Mini player

/// The lecture in the player, as the tab bar's own accessory (the system
/// draws its glass): the cover, the lecture and "Topic · Lecturer", play/pause
/// and a skip forward. When the bar is collapsed it sits inline beside it and
/// keeps only the lecture and play/pause. A tap opens the player on the
/// current tab.
struct MiniPlayerBar: View {
    let open: () -> Void
    /// Beside the collapsed tab bar: the lecture and play/pause only.
    var inline = false
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        HStack(spacing: 10) {
            Button(action: open) {
                HStack(spacing: 10) {
                    CoverImage(url: player.topic?.coverURL, size: inline ? 26 : 34, corner: inline ? 13 : 8)
                        .overlay {
                            GlassRim(shape: RoundedRectangle(cornerRadius: inline ? 13 : 8, style: .continuous),
                                     width: 0.75)
                        }
                        .flattened()
                    VStack(alignment: .leading, spacing: 0) {
                        Text(player.currentLecture?.displayTitle(at: player.currentIndex) ?? player.topic?.title ?? "")
                            .font(.app(.subheadline, weight: .semibold))
                            .foregroundStyle(Palette.text)
                        if !inline {
                            Text(verbatim: subtitle)
                                .font(.app(.caption))
                                .foregroundStyle(Palette.secondaryText)
                        }
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(String(localized: "Opens the player"))

            Button { player.togglePlayPause() } label: {
                ZStack {
                    if player.isBuffering {
                        ProgressView().tint(Palette.text)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.ui(19))
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(player.isPlaying ? String(localized: "Pause") : String(localized: "Play"))
            if !inline {
                Button { player.skip(forward: true) } label: {
                    Image(systemName: skipGlyph)
                        .font(.ui(17, weight: .medium))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(player.skipLabel(forward: true))
            }
        }
        .foregroundStyle(Palette.text)
        .padding(.leading, inline ? 6 : 8)
        .padding(.trailing, 8)
    }

    private var skipGlyph: String {
        let seconds = Int(player.skipForward)
        return [5, 10, 15, 30, 45, 60, 75, 90].contains(seconds) ? "goforward.\(seconds)" : "goforward"
    }

    private var subtitle: String {
        [player.topic?.title, player.topic?.lecturer].compactMap { $0 }.filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

/// The mini player as the iOS 26 tab bar's accessory, which follows the bar
/// as it collapses.
@available(iOS 26.1, *)
struct MiniPlayerAccessory: View {
    let open: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        MiniPlayerBar(open: open, inline: placement == .inline)
    }
}

/// The mini player before iOS 26: a capsule of its own floating just above
/// the tab bar, drawn the way the system draws the accessory.
struct FloatingMiniPlayer: View {
    let open: () -> Void
    private let shape = Capsule(style: .continuous)

    var body: some View {
        MiniPlayerBar(open: open)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: shape)
            .overlay { GlassRim(shape: shape, width: 0.75) }
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
