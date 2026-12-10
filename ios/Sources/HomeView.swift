import SwiftUI

/// Home's rows from the backend, held globally so they survive a rebuild and
/// show at once when the tab comes back.
@MainActor
final class HomeFeedModel: ObservableObject {
    static let shared = HomeFeedModel()

    @Published private(set) var feed: HomeFeed?
    @Published private(set) var loading = false
    @Published private(set) var failed = false
    /// The catalog language the rows were loaded in.
    private(set) var language: String?

    private let api: LibraryProviding

    init(api: LibraryProviding = API.library) { self.api = api }

    func refresh() async {
        let language = CatalogLanguageStore.shared.language
        loading = true
        failed = false
        do {
            let feed = try await api.home(language: language)
            self.feed = feed
            self.language = language
        } catch {
            if !error.isCancellation { failed = true }
        }
        if !Task.isCancelled { loading = false }
    }
}

/// Route to every new topic, paged.
struct NewTopicsRoute: Hashable {}

/// The first tab: the lectures being listened to (the latest as a card), the
/// lecture of the day, then five each of the lectures trending (a tap plays
/// one), the newest topics on a shelf of covers and the newest selections.
/// The bar carries the app's sign, and buttons for search and the listening
/// calendar.
struct HomeView: View {
    @ObservedObject private var model = HomeFeedModel.shared
    @ObservedObject private var languages = CatalogLanguageStore.shared
    @ObservedObject private var recents = RecentsStore.shared
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var router: NavRouter
    @StateObject private var starter = LectureStarter()

    /// Cards in each row.
    private static let limit = 5

    var body: some View {
        List {
            // The catalog's languages head the page and scroll away with it.
            CatalogLanguagePicker()
                .padding(.horizontal, RowMetrics.margin)
                .padding(.top, 4)
                .padding(.bottom, 8)
                .bareRow()

            // The latest one as a card glowing in its cover's colour, with
            // the others under "Continue" as rows.
            if let first = unfinished.first {
                ContinueRow(item: first, starter: starter, featured: true)
                    .bareRow(insets: EdgeInsets(top: 4, leading: RowMetrics.margin,
                                                bottom: 8, trailing: RowMetrics.margin))
            }
            if unfinished.count > 1 {
                Section {
                    ForEach(unfinished.dropFirst().indexed, id: \.element.id) { i, item in
                        ContinueRow(item: item, starter: starter).zebraRow(i).plainRow()
                    }
                } header: {
                    PlainSectionHeader(title: String(localized: "Continue"))
                }
            }

            if let hit = model.feed?.lectureOfTheDay {
                Section {
                    let current = player.isCurrent(topicID: hit.topic.id, lectureID: hit.lecture.id)
                    FeatureCard(coverURL: hit.topic.coverURL,
                                title: hit.lecture.displayTitle(at: hit.index),
                                subtitle: "\(hit.topic.title) · \(hit.topic.lecturer.name)",
                                loading: starter.isLoading(hit),
                                playing: current && player.isPlaying,
                                action: { starter.play(hit, player: player, router: router) }) {
                        Text(verbatim: ([lectureFacts(hit.lecture)].compactMap { $0 }
                                        + [formatTime(hit.lecture.duration)]).joined(separator: " · "))
                            .font(.rowCaption.monospacedDigit())
                            .foregroundStyle(Palette.secondaryText)
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                    .bareRow(insets: EdgeInsets(top: 0, leading: RowMetrics.margin,
                                                bottom: 8, trailing: RowMetrics.margin))
                } header: {
                    PlainSectionHeader(title: String(localized: "Lecture of the Day"))
                }
            }

            if let feed = model.feed {
                if !feed.trending.isEmpty {
                    Section {
                        ForEach(feed.trending.indexed, id: \.element.id) { i, hit in
                            RowButton(action: { starter.play(hit, player: player, router: router) }) {
                                LectureLine(hit, loading: starter.isLoading(hit),
                                            isCurrent: player.isCurrent(topicID: hit.topic.id, lectureID: hit.lecture.id))
                            }
                            .zebraRow(i)
                        }
                        .plainRow()
                    } header: {
                        PlainSectionHeader(title: String(localized: "Trending"))
                    }
                }
                if !feed.newTopics.isEmpty {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .top, spacing: 16) {
                                ForEach(feed.newTopics) { TopicCard(topic: $0) }
                            }
                            .padding(.horizontal, RowMetrics.margin)
                            .padding(.vertical, 16)
                        }
                        .bareRow()
                    } header: {
                        PlainSectionHeader(title: String(localized: "New Topics"))
                            .overlay(alignment: .trailing) {
                                SectionHeaderButton(title: String(localized: "All")) {
                                    router.push(NewTopicsRoute())
                                }
                            }
                    }
                }
                if !feed.selections.isEmpty {
                    Section {
                        ForEach(feed.selections.indexed, id: \.element.id) { i, selection in
                            SelectionRow(selection: selection, showsLecturer: true).zebraRow(i)
                        }
                        .plainRow()
                    } header: {
                        PlainSectionHeader(title: String(localized: "Selections"))
                    }
                }
            } else if model.loading {
                HStack { Spacer(); ClassicSpinner(); Spacer() }
                    .padding(.vertical, 16)
                    .listRowSeparator(.hidden)
                    .plainRow()
            } else if model.failed {
                ErrorRetryRow(message: String(localized: "Couldn’t load the catalog")) {
                    Task { await model.refresh() }
                }
                .listRowSeparator(.hidden)
                .plainRow()
            }
        }
        .listStyle(.plain)
        .plainBackground(emptyRowHeight: RowMetrics.bookRowHeight)
        .rootNavigationTitle("Home")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink(value: ListeningCalendarRoute()) {
                    Image(systemName: "calendar").barGlyph()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Calendar"))
                NavigationLink(value: SearchRoute()) {
                    Image(systemName: "magnifyingglass").barGlyph()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Search"))
            }
        }
        .classicRefreshable { await model.refresh() }
        .onDisappear { starter.cancel() }
        // Loads at first, and again whenever the catalog language changes.
        .task(id: languages.language) {
            if model.feed == nil || model.language != languages.language { await model.refresh() }
        }
    }

    /// "1972 · Bombay", or nil when neither is known.
    private func lectureFacts(_ lecture: Lecture) -> String? {
        let facts = [lecture.year.map(String.init), lecture.event].compactMap { $0 }
        return facts.isEmpty ? nil : facts.joined(separator: " · ")
    }

    /// The topics listened to lately and not finished, newest first: each
    /// row is the lecture it was left on.
    private var unfinished: [RecentTopic] {
        Array(recents.items.filter { !PlaybackMath.isFinished($0.fraction) }.prefix(Self.limit))
    }
}

/// The lecture a topic was left on, under "Continue"; a tap resumes it
/// where it was left.
private struct ContinueRow: View {
    let item: RecentTopic
    @ObservedObject var starter: LectureStarter
    /// The latest one, set as a card: its cover, the lecture's progress and
    /// the saffron play mark.
    var featured = false

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var router: NavRouter
    /// The topic's lectures, fetched when neither the cache nor a download has them.
    @State private var fetched: [Lecture]?

    var body: some View {
        if featured { card } else { row }
    }

    private var card: some View {
        let spot = self.spot
        let duration = spot?.lecture.duration ?? 0
        let time = entry?.time ?? 0
        let lectureID = entry?.lectureID
        let current = lectureID.map { player.isCurrent(topicID: item.id, lectureID: $0) } ?? false
        // The lecture's share heard, from its length when known, else as saved.
        let fraction = duration > 0 ? time / duration : (entry?.fraction ?? item.fraction)
        return ContinueCard(coverURL: item.summary.coverURL,
                            title: spot.map { $0.lecture.displayTitle(at: $0.index) } ?? fallbackTitle,
                            subtitle: "\(item.title) · \(item.summary.lecturer.name)",
                            fraction: fraction,
                            left: duration > 0 ? String(localized: "\(formatTime(max(duration - time, 0))) left") : nil,
                            loading: starter.loading == rowID,
                            current: current, playing: current && player.isPlaying,
                            open: { router.push(item.summary) },
                            action: { current ? player.togglePlayPause() : resume() })
            .task(id: item.id) {
                guard lectures == nil else { return }
                fetched = try? await TopicCache.shared.resolve(item.id).detail.lectures
            }
    }

    private var row: some View {
        let spot = self.spot
        let lectureID = entry?.lectureID
        return RowButton(action: resume) {
            LectureLine(title: spot.map { $0.lecture.displayTitle(at: $0.index) } ?? fallbackTitle,
                        topic: item.title, lecturer: item.summary.lecturer.name,
                        detail: spot.map { formatTime($0.lecture.duration) }, loading: starter.loading == rowID,
                        isCurrent: lectureID.map { player.isCurrent(topicID: item.id, lectureID: $0) } ?? false,
                        coverURL: item.summary.coverURL, hasCover: true)
        }
        .task(id: item.id) {
            guard lectures == nil else { return }
            fetched = try? await TopicCache.shared.resolve(item.id).detail.lectures
        }
    }

    private var rowID: String { "continue-\(item.id)" }

    private func resume() {
        starter.play(rowID, topicID: item.id, lectureID: entry?.lectureID, summary: item.summary,
                     player: player, router: router)
    }

    private var entry: ProgressStore.Entry? { ProgressStore.entry(topicID: item.id) }

    private var lectures: [Lecture]? {
        TopicCache.shared.get(item.id)?.detail.lectures
            ?? DownloadManager.shared.savedTopics[item.id]?.lectures ?? fetched
    }

    /// The lecture the topic was left on.
    private var spot: (lecture: Lecture, index: Int)? {
        guard let entry, let lectures, let index = entry.index(in: lectures) else { return nil }
        return (lectures[index], index)
    }

    /// Until the topic's lectures are at hand: the lecture's title as it was
    /// last heard, or the topic's.
    private var fallbackTitle: String {
        let lectureID = entry?.lectureID
        return ListeningLog.shared.lectures.first { $0.topic.id == item.id && $0.lectureID == lectureID }?
            .lectureTitle ?? item.title
    }
}

/// The lecture to pick up, as a card glowing in its cover's colour: the
/// cover, the lecture, "Topic · Lecturer", how far through, and one amber
/// button that resumes (or pauses, when it's the one playing). Tapping the
/// card elsewhere opens the topic.
struct ContinueCard: View {
    let coverURL: URL?
    let title: String
    let subtitle: String
    let fraction: Double
    let left: String?
    let loading: Bool
    let current: Bool
    let playing: Bool
    let open: () -> Void
    let action: () -> Void
    @StateObject private var tint = CoverTint()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                CoverImage(url: coverURL, width: 96, corner: 10)
                    .bookCover(corner: 10)
                    .shadow(color: tint.color.opacity(0.6), radius: 18, y: 8)
                VStack(alignment: .leading, spacing: 5) {
                    Text((current ? String(localized: "Now Playing") : String(localized: "Continue")).uppercased())
                        .font(.app(.caption, weight: .heavy))
                        .tracking(1)
                        .foregroundStyle(Palette.accent)
                    Text(title)
                        .font(.app(.title3, weight: .heavy))
                        .foregroundStyle(Palette.text)
                        .lineLimit(3)
                        // A list row sizes the card at the title's one-line
                        // height otherwise, cutting a long title short.
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: subtitle)
                        .font(.app(.subheadline))
                        .foregroundStyle(Palette.text.opacity(0.75))
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if fraction > 0 {
                HStack(spacing: 12) {
                    ClassicProgressBar(value: fraction, height: 4)
                    if let left {
                        Text(verbatim: left)
                            .font(.app(.caption, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Palette.text.opacity(0.7))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
            Button(action: action) {
                HStack(spacing: 8) {
                    if loading {
                        ClassicSpinner(color: Palette.onAccent)
                    } else {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                    }
                    Text(playing ? "Pause" : "Resume")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primaryPill)
            .disabled(loading)
        }
        .padding(18)
        .background {
            BlurredCover(url: coverURL, color: tint.color.mix(with: Palette.surface, by: 0.4), radius: 50)
                .overlay { Color.black.opacity(0.35) }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
                }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .accessibilityElement(children: .contain)
        .onChange(of: coverURL, initial: true) { _, url in tint.load(url) }
    }
}

/// A lecture set apart on Home ("Lecture of the Day"): a dark rounded card
/// with the cover, the title, "Topic · Lecturer", a line of the caller's and a
/// round play key on the right.
struct FeatureCard<Footer: View>: View {
    let coverURL: URL?
    let title: String
    let subtitle: String
    var loading: Bool
    var playing: Bool
    let action: () -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                CoverImage(url: coverURL, width: 58, corner: 8)
                    .bookCover(corner: 8)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.app(.headline, weight: .bold))
                        .foregroundStyle(Palette.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: subtitle)
                        .font(.rowSubtitle)
                        .foregroundStyle(Palette.detailText)
                        .lineLimit(1)
                    footer
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                playMark
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var playMark: some View {
        ZStack {
            Circle().fill(Palette.text)
            if loading {
                ProgressView().tint(Palette.background)
            } else {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.ui(17))
                    .foregroundStyle(Palette.background)
                    .offset(x: playing ? 0 : 1)
            }
        }
        .frame(width: 44, height: 44)
    }
}
