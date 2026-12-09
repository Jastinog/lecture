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
        .background(TabBarHider())
    }
}

/// The Now Playing screen: the cover in its gold frame on the storm cloud,
/// the lecture's title in the serif, the scrubber, the transport around the
/// saffron play key, and one row of tools — speed, sleep timer, bookmark and
/// where the sound goes.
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
    /// The previous screen's title, for the back button.
    @State private var backTitle = String(localized: "Back")
    @EnvironmentObject private var router: NavRouter

    var body: some View {
        main
            .toolbar(.hidden, for: .navigationBar)
            // The bar is hidden; this names the back button of the screens it pushes.
            .navigationTitle("Player")
            .background(PreviousTitleReader { backTitle = $0.isEmpty ? String(localized: "Back") : $0 })
            .background(TabBarHider())
            .onChange(of: player.topic?.id) { showingChapters = false }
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
                    .padding(.top, 22)
                    .padding(.horizontal, 24)
            }
            PlayerScrubber(clock: player.clock, chapterKey: chapterKey, seek: player.seek)
                .padding(.horizontal, 24)
                .padding(.top, showingChapters ? 12 : 18)
            transport
                .padding(.horizontal, 20)
                .padding(.top, 6)
            toolsRow
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 8)
        }
        // The stack keeps room for the tab bar even here; take it back and
        // keep clear of the home indicator only.
        .padding(.bottom, Self.homeIndicator)
        .ignoresSafeArea(.container, edges: .bottom)
        .background(PinstripeBackground())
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

    /// Back on the left, the list on the right, and what's playing — the
    /// topic, the lecture's place in it — in small capitals between them.
    private var header: some View {
        HStack {
            BackBarButton(title: backTitle, action: onClose)
                .frame(maxWidth: Self.barSide, alignment: .leading)
            Spacer(minLength: 0)
            Button {
                withAnimation(.easeInOut(duration: 0.3)) { showingChapters.toggle() }
            } label: {
                Image(systemName: showingChapters ? "photo" : "list.bullet")
                    .barGlyph()
            }
            .buttonStyle(.plain)
            // Enabled even for a one-lecture topic: the list also holds its bookmarks.
            .disabled(player.topic == nil)
            .accessibilityLabel(showingChapters ? "Artwork" : "Lectures and Bookmarks")
        }
        .overlay {
            VStack(spacing: 2) {
                Text((player.topic?.title ?? "").uppercased())
                    .font(.label)
                    .tracking(1.5)
                    .foregroundStyle(Palette.secondaryText)
                HStack(spacing: 5) {
                    if player.isBuffering {
                        ProgressView().controlSize(.mini).tint(Palette.accent)
                    } else if player.isPlaying {
                        EqualizerBars(isPlaying: true).scaleEffect(0.7).frame(width: 12, height: 11)
                    }
                    Text(statusText)
                        .contentTransition(.identity)
                }
                .font(.helvetica(12, weight: .medium))
                .foregroundStyle(Palette.accent)
            }
            .lineLimit(1)
            .padding(.horizontal, Self.barSide + 4)
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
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
            Turntable(glow: Palette.accent, diameter: diameter,
                      isPlaying: player.isPlaying, clock: player.clock,
                      seek: player.seek, togglePlay: player.togglePlayPause)
                .offset(x: Turntable.centreShift * diameter / 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 160)
        .padding(.top, 8)
    }

    /// The lecture's title in the serif, the lecturer under it, and the
    /// year and place on a line of their own, so neither is cut off.
    private var titleBlock: some View {
        VStack(spacing: 4) {
            Text(player.currentLecture?.displayTitle(at: player.currentIndex) ?? "")
                .font(.serif(22, relativeTo: .title2))
                .foregroundStyle(Palette.text)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.bottom, 2)
            if let lecturer = player.topic?.lecturer, !lecturer.isEmpty {
                Text(lecturer)
                    .font(.app(.subheadline))
                    .foregroundStyle(Palette.detailText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            if !lectureFacts.isEmpty {
                Text(lectureFacts)
                    .font(.rowCaption)
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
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
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(Palette.onSaffron)
                    .frame(width: 74, height: 74)
                    .background(RoundedRectangle(cornerRadius: 2).fill(Palette.saffron))
                    .contentShape(Rectangle())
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
                .font(.system(size: 26, weight: .light))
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
                .font(.system(size: size))
                .foregroundStyle(Palette.text)
                .frame(width: 48, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    /// The speed, the sleep timer, a bookmark, the record's noise and the
    /// audio route: five equal cells over a gold hairline.
    private var toolsRow: some View {
        HStack(spacing: 0) {
            NavigationLink(value: PlayerRoute.speed) {
                ToolCell(caption: String(localized: "Speed")) {
                    Text(AudioPlayer.rateLabel(player.rate))
                        .font(.helvetica(15, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(player.hasTopicRate ? Palette.accent : Palette.text)
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Speed \(AudioPlayer.rateLabel(player.rate))")
            .accessibilityHint(player.hasTopicRate ? "This topic’s own speed" : "")
            .animation(.snappy, value: player.rate)
            NavigationLink(value: PlayerRoute.sleepTimer) {
                ToolCell(caption: String(localized: "Timer")) {
                    SleepTimerLabel(clock: player.clock, mode: player.sleepMode)
                }
            }
            .buttonStyle(PressStyle())
            Button(action: addBookmark) {
                ToolCell(caption: bookmarkAdded ? String(localized: "Saved") : String(localized: "Bookmark")) {
                    Image(systemName: bookmarkAdded ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 19, weight: .light))
                        .foregroundStyle(bookmarkAdded ? Palette.accent : Palette.text)
                }
            }
            .buttonStyle(PressStyle())
            .disabled(player.topic == nil)
            VinylToolCell()
            ToolCell(caption: String(localized: "Output")) {
                RoutePicker().frame(width: 30, height: 26)
            }
        }
        .padding(.top, 10)
        .overlay(alignment: .top) { Palette.goldLine.frame(height: 1) }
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

/// The record's surface noise on or off, gold while it's on.
private struct VinylToolCell: View {
    @ObservedObject private var vinyl = VinylAmbience.shared

    var body: some View {
        Button { vinyl.isOn.toggle() } label: {
            ToolCell(caption: String(localized: "Vinyl")) {
                Image(systemName: "record.circle")
                    .font(.system(size: 19, weight: .light))
                    .foregroundStyle(vinyl.isOn ? Palette.accent : Palette.text)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Vinyl Sound")
        .accessibilityValue(vinyl.isOn ? "On" : "Off")
    }
}

/// One cell of the player's tool row: its value or glyph over a small caption.
private struct ToolCell<Value: View>: View {
    let caption: String
    @ViewBuilder var value: Value

    var body: some View {
        VStack(spacing: 4) {
            value.frame(height: 24)
            Text(caption)
                .font(.helvetica(10, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .contentShape(Rectangle())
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

/// A borderless button that dims under the finger.
private struct PressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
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
            .font(.helvetica(12, weight: .medium).monospacedDigit())
            .foregroundStyle(Palette.secondaryText)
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
        Group {
            if mode == .off {
                // Off: the glyph, like its neighbours; set: what's left, in gold.
                Image(systemName: "moon.zzz")
                    .font(.system(size: 19, weight: .light))
                    .foregroundStyle(Palette.text)
            } else {
                Text(label)
                    .font(.helvetica(15, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.accent)
            }
        }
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
                                .rowForeground(current ? Palette.selection : Palette.text)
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
                .font(.helvetica(20, weight: .semibold).monospacedDigit())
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
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Palette.accent)
                .frame(width: 44, height: 44)
                .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.goldLine, lineWidth: 1) }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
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

/// The lecture in the player, in a strip over the tab bar: its cover, title
/// and "Topic · Lecturer", play/pause, and the lecture's progress as a gold
/// line along the top. A tap opens the player on the current tab.
struct MiniPlayerBar: View {
    let open: () -> Void
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    CoverImage(url: player.topic?.coverURL, width: 28)
                        .overlay { Rectangle().strokeBorder(Palette.goldLine, lineWidth: 1) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.currentLecture?.displayTitle(at: player.currentIndex) ?? player.topic?.title ?? "")
                            .font(.rowTitle)
                            .foregroundStyle(Palette.text)
                        Text(verbatim: subtitle)
                            .font(.rowCaption)
                            .foregroundStyle(Palette.secondaryText)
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
                        ProgressView().tint(Palette.accent)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Palette.accent)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? String(localized: "Pause") : String(localized: "Play"))
        }
        .padding(.leading, RowMetrics.margin)
        .padding(.trailing, RowMetrics.margin - 10)
        .frame(height: TabBarTracker.miniPlayerHeight)
        .background(Palette.navBarTint)
        .overlay(alignment: .top) { MiniPlayerProgress(clock: player.clock) }
    }

    private var subtitle: String {
        [player.topic?.title, player.topic?.lecturer].compactMap { $0 }.filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

/// The mini player's progress: a gold line over the hairline, redrawn with
/// the clock alone.
private struct MiniPlayerProgress: View {
    @ObservedObject var clock: PlaybackClock

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Palette.goldLine
                Palette.accent.frame(width: geo.size.width * clock.fraction)
            }
        }
        .frame(height: 2)
    }
}
