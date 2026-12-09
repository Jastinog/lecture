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
                .padding(.top, 12)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Palette.cell)

            if !unfinished.isEmpty {
                Section {
                    ForEach(unfinished.indexed, id: \.element.id) { i, item in
                        if i == 0 {
                            ContinueRow(item: item, starter: starter, featured: true)
                                .padding(.horizontal, RowMetrics.margin)
                                .padding(.vertical, 12)
                                .listRowInsets(EdgeInsets())
                                .listRowSeparator(.hidden)
                                .listRowBackground(Palette.cell)
                        } else {
                            ContinueRow(item: item, starter: starter).zebraRow(i).plainRow()
                        }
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
                                prominent: false, loading: starter.isLoading(hit),
                                playing: current && player.isPlaying,
                                action: { starter.play(hit, player: player, router: router) }) {
                        Text(verbatim: ([lectureFacts(hit.lecture)].compactMap { $0 }
                                        + [formatTime(hit.lecture.duration)]).joined(separator: " · "))
                            .font(.rowCaption.monospacedDigit())
                            .foregroundStyle(Palette.secondaryText)
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, RowMetrics.margin)
                    .padding(.vertical, 12)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Palette.cell)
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
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Palette.cell)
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
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { AppWordmark() }
            // The wordmark stands for the title.
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink(value: ListeningCalendarRoute()) {
                    CalendarGlyph().frame(width: 40, height: 44).contentShape(Rectangle())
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
        return FeatureCard(coverURL: item.summary.coverURL,
                           title: spot.map { $0.lecture.displayTitle(at: $0.index) } ?? fallbackTitle,
                           subtitle: "\(item.title) · \(item.summary.lecturer.name)",
                           prominent: true, loading: starter.loading == rowID,
                           playing: current && player.isPlaying, action: resume) {
            // The lecture's share heard, from its length when known, else as saved.
            let fraction = duration > 0 ? time / duration : (entry?.fraction ?? item.fraction)
            if fraction > 0 {
                HStack(spacing: 8) {
                    ClassicProgressBar(value: fraction, height: 8)
                    if duration > 0 {
                        Text("\(formatTime(max(duration - time, 0))) left")
                            .font(.rowCaption.monospacedDigit())
                            .foregroundStyle(Palette.secondaryText)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .padding(.top, 6)
            }
        }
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

/// A lecture set apart at the head of Home ("Continue", "Lecture of the
/// Day"): its framed cover, the title, "Topic · Lecturer", a line of the
/// caller's, and a square play mark on the right — saffron for the main
/// action, a gold outline for the rest. Both cards share this one shape.
struct FeatureCard<Footer: View>: View {
    let coverURL: URL?
    let title: String
    let subtitle: String
    /// Saffron play mark (the screen's main action) or a gold outline.
    var prominent: Bool
    var loading: Bool
    var playing: Bool
    let action: () -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                CoverImage(url: coverURL, width: 54)
                    .goldFrame(gap: 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.serif(20, relativeTo: .title3))
                        .foregroundStyle(Palette.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: subtitle)
                        .font(.rowDetail)
                        .foregroundStyle(Palette.secondaryText)
                        .lineLimit(1)
                    footer
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                playMark
            }
            .padding(14)
            // A panel without a rule of its own: the section's gold line over
            // it and the cover's frame are enough lines.
            .background(Palette.panel)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var playMark: some View {
        let ink = prominent ? Palette.onSaffron : Palette.accent
        return ZStack {
            if prominent {
                RoundedRectangle(cornerRadius: 2).fill(Palette.saffron)
            } else {
                RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.accent.opacity(0.7), lineWidth: 1)
            }
            if loading {
                ProgressView().tint(ink)
            } else {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(ink)
            }
        }
        .frame(width: 46, height: 46)
    }
}
