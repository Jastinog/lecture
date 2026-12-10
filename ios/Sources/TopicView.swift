import SwiftUI

/// A topic's page, after Saga's book page: the cover large and centred in its
/// own blurred glow, the figures, the buttons, then Lectures | Details
/// switching what follows.
struct TopicView: View {
    private let id: Int
    private let initialDetail: TopicDetail?
    private let seed: Topic?

    init(topic: Topic) {
        id = topic.id
        initialDetail = nil
        seed = topic
        // Seed from the page cache so a reopened topic (or the view rebuild when
        // playback starts) shows instantly instead of flashing a spinner.
        let cached = TopicCache.shared.get(topic.id)
        _page = State(initialValue: cached)
        _loading = State(initialValue: cached == nil)
    }

    /// A downloaded topic, opened from Downloads: its lectures without the extras.
    init(detail: TopicDetail) {
        id = detail.id
        initialDetail = detail
        seed = nil
    }

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var router: NavRouter
    @ObservedObject private var dl = DownloadManager.shared
    @ObservedObject private var choices = LanguageChoiceStore.shared
    @State private var page: TopicPage?
    @State private var loading = true
    @State private var failed = false
    @State private var tab = TopicTab.lectures
    @StateObject private var tint = CoverTint()
    /// How far the page is scrolled, for the glow to ride up with the head.
    @State private var scroll = PageScroll()

    var body: some View {
        Group {
            if loading {
                ClassicSpinner()
            } else if let page {
                content(page)
            } else if failed {
                LoadFailedState { await load() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ScrollingGlow(url: coverURL, color: tint.color, scroll: scroll) }
        .classicNavigationTitle(page?.detail.title ?? seed?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: id) { await load() }
        .onChange(of: coverURL, initial: true) { _, url in tint.load(url) }
    }

    private var coverURL: URL? {
        page.map { dl.coverURL(for: $0.detail) } ?? seed?.coverURL
    }

    private func content(_ page: TopicPage) -> some View {
        let language = chosenLanguage(page)
        // What the page lists and plays: the lectures in the chosen language.
        let topic = page.detail.only(language: language)
        var shown = page
        shown.detail = topic
        return List {
            Section {
                TopicPageHead(page: shown, cover: dl.coverURL(for: topic), glow: tint.color,
                              progress: progressLine(topic)) {
                    listenButton(topic, whole: page.detail, summary: page.summary)
                    TopicShelfButton(topic: page.summary)
                    // Downloads keep the whole topic, whatever the page shows.
                    TopicDownloadButton(topic: page.detail, dl: dl)
                }
                .listRowSeparator(.hidden)
                .plainRow(background: .clear)

                ClassicSegmentedControl(options: TopicTab.allCases.map { ($0, $0.title) },
                                        selection: $tab)
                    .padding(.bottom, 6)
                    .listRowSeparator(.hidden)
                    .plainRow(background: .clear)
            }

            switch tab {
            case .lectures:
                if page.detail.languages.count > 1 {
                    LanguageSwitcher(languages: switcherLanguages(page), lecturerID: lecturerID(page),
                                     selection: language)
                }
                lectures(topic, whole: page.detail, summary: page.summary,
                         tagged: language == nil && page.detail.languages.count > 1)
            case .details: details(page)
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(0)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectHidden(true, for: .top)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            scroll.y = y
        }
        .environment(\.fieldLabelWidth, FieldRow.labelWidth(fitting: information(page).map(\.label) + ["lecturer"]))
    }

    /// The description, the facts as Contacts fields and more from the lecturer.
    @ViewBuilder
    private func details(_ page: TopicPage) -> some View {
        if let description = page.description, !description.isEmpty {
            Section {
                TopicDescription(text: description)
                    .padding(.vertical, 10)
                    .listRowSeparator(.hidden)
                    .plainRow()
            } header: {
                PlainSectionHeader(title: String(localized: "Description"))
            }
        }

        Section {
            Group {
                RowLink(value: page.lecturer ?? Lecturer(id: page.summary.lecturer.id, name: page.summary.lecturer.name)) {
                    FieldRow(label: String(localized: "lecturer", comment: "Topic information label"), value: page.summary.lecturer.name)
                }
                .zebraRow(0)
                ForEach(information(page).indexed, id: \.element.label) { i, field in
                    FieldRow(label: field.label, value: field.value, lines: 6)
                        .zebraBackground(i + 1)
                }
            }
            .plainRow()
        } header: {
            PlainSectionHeader(title: String(localized: "Information"))
        }

        if !page.related.isEmpty {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: RowMetrics.margin) {
                        ForEach(page.related) { topic in
                            NavigationLink(value: topic) { RelatedCard(topic: topic) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, RowMetrics.margin)
                    .padding(.vertical, 10)
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            } header: {
                PlainSectionHeader(title: String(localized: "More from \(page.summary.lecturer.name)"))
            }
        }
    }

    /// The facts the App Store kept under "Information", label and value.
    private func information(_ page: TopicPage) -> [(label: String, value: String)] {
        let topic = page.detail
        var fields: [(String, String?)] = []
        fields.append((String(localized: "group", comment: "Topic information label"), page.summary.group?.name))
        if !topic.lectures.isEmpty {
            fields.append((String(localized: "lectures", comment: "Topic information label"), topic.lectures.count.formatted()))
            fields.append((String(localized: "length", comment: "Topic information label"), formatDuration(topic.totalDuration)))
        }
        fields.append((String(localized: "language", comment: "Topic information label"), page.languages.isEmpty ? nil : page.languages.map(\.name).joined(separator: ", ")))
        fields.append((String(localized: "years", comment: "Topic information label"), page.years.map { $0.lowerBound == $0.upperBound ? "\($0.lowerBound)" : "\($0.lowerBound)–\($0.upperBound)" }))
        fields.append((String(localized: "added", comment: "Topic information label"), page.addedDate.map { $0.formatted(.dateTime.day().month(.abbreviated).year().locale(AppLanguage.current.locale)) }))
        return fields.compactMap { label, value in value.map { (label, $0) } }
    }

    /// The language the page is narrowed to: the one last chosen for this
    /// lecturer, if the topic has it and more than one language; else all.
    private func chosenLanguage(_ page: TopicPage) -> String? {
        let languages = page.detail.languages
        guard languages.count > 1 else { return nil }
        return choices.language(lecturerID: lecturerID(page), among: languages)
    }

    private func lecturerID(_ page: TopicPage) -> Int {
        page.detail.lecturerID ?? page.summary.lecturer.id
    }

    /// The topic's languages for the switcher, named as the page names them;
    /// a downloaded copy has no names, so those show their tags.
    private func switcherLanguages(_ page: TopicPage) -> [Language] {
        page.detail.languages.map { code in
            page.languages.first { $0.code == code } ?? Language(code: code, name: Language.tag(code))
        }
    }

    /// Music's track list: every lecture, the one playing marked. `topic` is
    /// what's listed (maybe narrowed to one language), `whole` the topic as
    /// downloads keep it. `tagged` marks each lecture with its language.
    private func lectures(_ topic: TopicDetail, whole: TopicDetail, summary: Topic, tagged: Bool) -> some View {
        Section {
            let loaded = player.holds(topic)
            let saved = ProgressStore.entry(topicID: topic.id)
            // Where the listener is: the player's live lecture, else the saved one.
            let reached = loaded ? player.currentIndex : saved?.index(in: topic.lectures)
            ForEach(Array(topic.lectures.enumerated()), id: \.element.id) { index, lecture in
                LectureRow(
                    index: index, lecture: lecture,
                    isCurrent: player.isCurrent(topicID: topic.id, lectureID: lecture.id),
                    played: index == reached
                        ? (loaded ? .live(player.clock)
                                  : .fixed(lecture.duration > 0 ? (saved?.time ?? 0) / lecture.duration : 0))
                        : nil,
                    language: tagged ? lecture.language : nil,
                    downloaded: dl.isDownloaded(topic.id, lecture.id),
                    topicID: topic.id,
                    live: dl.live,
                    onPlay: {
                        if player.isCurrent(topicID: topic.id, lectureID: lecture.id) && loaded {
                            player.togglePlayPause()
                        } else {
                            player.load(topic: topic, summary: summary, index: index, whole: whole)
                            router.openPlayer()
                        }
                    },
                    onDownload: { dl.downloadLecture(topic: whole, lecture: lecture) },
                    onStopDownload: { dl.cancelLecture(topicID: topic.id, lectureID: lecture.id) }
                )
                .trackRow(index)
            }
            .plainRow()
        } header: {
            PlainSectionHeader(title: String(localized: "Lectures — \(topic.lectures.count)"))
        }
    }

    /// Where the listener is, as a grey line in the head: "Lecture 5 · 12:30",
    /// "Lecture 5" while it's in the player, or "Finished". Numbered as the
    /// page lists them.
    private func progressLine(_ topic: TopicDetail) -> String? {
        if player.topic?.id == topic.id, let current = player.currentLecture,
           let index = topic.lectures.firstIndex(where: { $0.id == current.id }) {
            return String(localized: "Lecture \(index + 1)")
        }
        if ProgressStore.isFinished(topicID: topic.id) { return String(localized: "Finished") }
        guard let entry = ProgressStore.entry(topicID: topic.id), entry.index > 0 || entry.time > 1,
              let index = entry.index(in: topic.lectures) else { return nil }
        return String(localized: "Lecture \(index + 1) · \(formatTime(entry.time))")
    }

    /// The main call to action, worded for where the listener is: "Listen",
    /// "Resume", "Pause" or "Start Over". Over lectures other than the ones
    /// playing, it loads these in their place, keeping the spot.
    private func listenButton(_ topic: TopicDetail, whole: TopicDetail, summary: Topic) -> some View {
        let loaded = player.holds(topic)
        let entry = ProgressStore.entry(topicID: topic.id)
        let finished = !loaded && ProgressStore.isFinished(topicID: topic.id)
        let started = entry.map { $0.index > 0 || $0.time > 1 } ?? false

        let title: LocalizedStringKey = loaded ? (player.isPlaying ? "Pause" : "Resume")
            : finished ? "Start Over" : started ? "Resume" : "Listen"

        return Button {
            if loaded {
                player.togglePlayPause()
            } else {
                if finished { ProgressStore.remove(topicID: topic.id) }
                player.load(topic: topic, summary: summary, whole: whole)
                router.openPlayer()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: loaded && player.isPlaying ? "pause.fill"
                      : finished ? "arrow.counterclockwise" : "play.fill")
                Text(title).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentTransition(.identity)
        }
        .buttonStyle(.primaryPill)
        .disabled(topic.lectures.isEmpty)
    }

    private func load() async {
        if let initialDetail {
            page = TopicPage(detail: initialDetail, summary: Topic(initialDetail), lecturer: nil, description: nil)
            loading = false
            return
        }
        failed = false
        // Shown at once; `resolve` then fetches it again if it's gone stale.
        if let cached = TopicCache.shared.get(id) {
            page = cached; loading = false
        }
        if page == nil { loading = true }
        do {
            let fetched = try await TopicCache.shared.resolve(id)
            guard !Task.isCancelled else { return }
            page = fetched
        } catch {
            guard !Task.isCancelled else { return }
            if page == nil { failed = true }
        }
        loading = false
    }
}

extension Palette {
    /// A Contacts field's label ("lecturer", "length").
    static let fieldLabel = secondaryText
}

/// How far the topic page is scrolled. Observable on its own so the scroll's
/// every frame redraws the glow alone, not the page.
@Observable
private final class PageScroll {
    var y: CGFloat = 0
}

/// The cover's glow behind the page, carried up with the head as the page
/// scrolls, fading into the stage before the sections start.
private struct ScrollingGlow: View {
    let url: URL?
    let color: Color
    let scroll: PageScroll

    var body: some View {
        GeometryReader { geo in
            BlurredCover(url: url, color: color)
                .overlay { Color.black.opacity(0.3) }
                .frame(height: geo.size.height * 0.62 + geo.safeAreaInsets.top)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                             .init(color: .black, location: 0.45),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
        }
        // Pulled down past the top, it stays put rather than leave a gap.
        .offset(y: -max(scroll.y, 0))
        .background(Palette.background.ignoresSafeArea())
    }
}

/// The page's head: the cover large and centred in its own glow, the title,
/// lecturer and group, the figures, then the buttons.
private struct TopicPageHead<Buttons: View>: View {
    let page: TopicPage
    let cover: URL?
    let glow: Color
    let progress: String?
    @ViewBuilder var buttons: Buttons

    var body: some View {
        let topic = page.detail
        VStack(spacing: 14) {
            CoverImage(url: cover, width: TopicPageMetrics.coverWidth, corner: 12, hiRes: true)
                .bookCover(corner: 12)
                .shadow(color: glow.opacity(0.8), radius: 36, y: 16)
                .padding(.bottom, 6)

            VStack(spacing: 5) {
                Text(topic.title)
                    .font(.app(.title2, weight: .heavy))
                    .foregroundStyle(Palette.text)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                Text(topic.lecturer)
                    .font(.app(.body, weight: .medium))
                    .foregroundStyle(Palette.detailText)
                    .lineLimit(2)
                if let group = page.summary.group?.name {
                    Text(group)
                        .font(.app(.subheadline))
                        .foregroundStyle(Palette.secondaryText)
                        .lineLimit(1)
                }
            }
            .multilineTextAlignment(.center)

            if !stats.isEmpty {
                HStack(spacing: 0) {
                    ForEach(stats.indices, id: \.self) { i in
                        VStack(spacing: 2) {
                            Text(stats[i].value)
                                .font(.app(.callout, weight: .bold))
                                .foregroundStyle(Palette.text)
                            Text(stats[i].label)
                                .font(.app(.caption))
                                .foregroundStyle(Palette.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 10) { buttons }
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    /// The lectures, their length and where the listener is, as a row of figures.
    private var stats: [(value: String, label: String)] {
        let topic = page.detail
        var items: [(String, String)] = []
        if !topic.lectures.isEmpty {
            items.append(("\(topic.lectures.count)", String(localized: "lectures")))
            items.append((formatDuration(topic.totalDuration), String(localized: "length", comment: "Topic information label")))
        }
        if let years = page.years {
            items.append((years.lowerBound == years.upperBound ? "\(years.lowerBound)" : "\(years.lowerBound)–\(years.upperBound)",
                          String(localized: "years", comment: "Topic information label")))
        }
        if let progress { items.append((progress, String(localized: "Continue"))) }
        return items
    }
}

/// What the page shows under its head.
enum TopicTab: CaseIterable {
    case lectures, details

    var title: String {
        switch self {
        case .lectures: return String(localized: "Lectures")
        case .details: return String(localized: "Details")
        }
    }
}

enum TopicPageMetrics {
    static let coverWidth: CGFloat = 190
}

extension EnvironmentValues {
    /// The width of the field labels' column on a topic page.
    @Entry var fieldLabelWidth: CGFloat = 60
}

/// A Contacts-style field: the label small and bold in a right-aligned column
/// as wide as the longest label on the page, the value in bold beside it.
private struct FieldRow: View {
    let label: String
    let value: String
    var lines = 2
    @Environment(\.fieldLabelWidth) private var labelWidth

    private static let labelFont = UIFont(name: "HelveticaNeue-Bold", size: 13) ?? .boldSystemFont(ofSize: 13)

    /// A column just wide enough for the widest of `labels`, as Contacts sized
    /// its own, so short labels don't sit far out in white space.
    static func labelWidth(fitting labels: [String]) -> CGFloat {
        let widest = labels.map { ($0 as NSString).size(withAttributes: [.font: labelFont]).width }.max() ?? 0
        return max(60, widest.rounded(.up))
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.app(.footnote, weight: .semibold))
                .rowForeground(Palette.fieldLabel)
                .frame(width: labelWidth, alignment: .trailing)
            Text(value)
                .font(.rowTitle)
                .rowForeground(Palette.text)
                .lineLimit(lines)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
        .frame(minHeight: 44)
    }
}

/// The download key in the head: an arrow, a ring filling while the lectures
/// come in, a check once all are here. Stopping and deleting confirm in an
/// action sheet.
private struct TopicDownloadButton: View {
    let topic: TopicDetail
    @ObservedObject var dl: DownloadManager
    /// Downloads starting/stopping show up here first; observing it keeps the
    /// state current.
    @ObservedObject private var live = DownloadManager.shared.live

    var body: some View {
        Group {
            if dl.isFullyDownloaded(topic) {
                Button {
                    ActionSheets.shared.show(String(localized: "This topic is downloaded to your phone."),
                                             [.destructive(String(localized: "Delete Download")) { dl.deleteTopic(topic.id) }])
                } label: {
                    Image(systemName: "checkmark").foregroundStyle(Palette.accent)
                }
                .accessibilityLabel("Downloaded")
            } else if dl.isTopicDownloading(topic) {
                Button {
                    ActionSheets.shared.show(nil, [SheetAction(title: String(localized: "Stop Download")) { dl.cancelTopic(topic) }])
                } label: {
                    ZStack {
                        Circle().stroke(.white.opacity(0.15), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: fraction)
                            .stroke(Palette.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "stop.fill").font(.ui(11))
                    }
                    .frame(width: 26, height: 26)
                }
                .accessibilityLabel("\(dl.downloadedCount(topic.id)) of \(topic.lectures.count)")
            } else {
                Button { dl.downloadTopic(topic) } label: { Image(systemName: "arrow.down") }
                    .accessibilityLabel("Download")
            }
        }
        .buttonStyle(.circle)
        .disabled(topic.lectures.isEmpty)
    }

    private var fraction: CGFloat {
        topic.lectures.isEmpty ? 0 : CGFloat(dl.downloadedCount(topic.id)) / CGFloat(topic.lectures.count)
    }
}

/// The topic's shelf mark: filled once it's on the shelf. The statuses come up
/// in an action sheet, as on a topic row's long press.
private struct TopicShelfButton: View {
    let topic: Topic
    @ObservedObject private var shelf = ShelfStore.shared

    var body: some View {
        let status = shelf.status(topic.id)
        Button { ShelfActions.show(for: topic) } label: {
            Image(systemName: status == nil ? "bookmark" : "bookmark.fill")
                .foregroundStyle(status == nil ? Palette.text : Palette.accent)
        }
        .buttonStyle(.circle)
        .accessibilityLabel(status?.shortTitle ?? String(localized: "Add to Shelf"))
    }
}

/// Another topic of the lecturer: the cover at the rows' size, the title under it.
private struct RelatedCard: View {
    let topic: Topic

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            CoverImage(url: topic.coverURL, width: 104, corner: 8)
                .bookCover(corner: 8)
                .padding(.bottom, 5)
            Text(topic.title)
                .font(.app(.footnote, weight: .semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(2)
            if let group = topic.group?.name {
                Text(group).font(.rowCaption).foregroundStyle(Palette.secondaryText).lineLimit(1)
            }
        }
        .frame(width: 104, alignment: .leading)
    }
}

/// The description, cut to six lines with "More" under it, as the App Store
/// cut an app's; "More" opens the rest in place.
struct TopicDescription: View {
    let text: String
    @State private var expanded = false
    @State private var truncated = false
    /// A line of the text, spacing included, at the reader's text size.
    @ScaledMetric(relativeTo: .subheadline) private var lineHeight: CGFloat = 21

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(.app(.subheadline))
                .foregroundStyle(Palette.bodyText)
                .lineSpacing(2)
                .lineLimit(expanded ? nil : 6)
                // Measure the full text against the cut one to know whether
                // "More" has anything to open.
                .background {
                    Text(text)
                        .font(.app(.subheadline))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { full in
                            truncated = full > 6 * lineHeight
                        }
                }
            if truncated && !expanded {
                Button("More") { withAnimation(.easeOut(duration: 0.25)) { expanded = true } }
                    .font(.app(.subheadline, weight: .bold))
                    .foregroundStyle(Palette.accent)
                    .buttonStyle(.plain)
            }
        }
    }
}

/// How far into a lecture the listener is.
enum LecturePlayed {
    case live(PlaybackClock)
    case fixed(Double)
}

/// A lecture's number in a track list, or the blue speaker on the one that's
/// playing, centred in a column that widens with the text size so "100" never
/// truncates. `ZebraRowBackground` rules the column off.
struct LectureNumber: View {
    let index: Int
    let isCurrent: Bool
    @ScaledMetric(relativeTo: .callout) private var width = RowMetrics.trackNumberWidth

    var body: some View {
        Group {
            if isCurrent {
                SpeakerGlyph(height: 13)
            } else {
                Text("\(index + 1)")
                    .font(.rowTitle)
                    .rowForeground(Palette.secondaryText)
            }
        }
        .frame(width: width)
    }
}

/// A lecture as Music listed a track: the number (the blue speaker on the one
/// that's playing), the title, the length, and the cloud while it isn't on the
/// phone. The row plays the lecture.
private struct LectureRow: View {
    let index: Int
    let lecture: Lecture
    let isCurrent: Bool
    /// Progress within this lecture, when it's where the listener is.
    let played: LecturePlayed?
    /// The lecture's language code, on a page listing more than one.
    let language: String?
    let downloaded: Bool
    let topicID: Int
    /// Observed only by the download indicator, so progress ticks redraw it alone.
    let live: DownloadProgress
    let onPlay: () -> Void
    let onDownload: () -> Void
    let onStopDownload: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            RowButton(action: onPlay) {
                HStack(spacing: 10) {
                    LectureNumber(index: index, isCurrent: isCurrent)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(lecture.displayTitle(at: index))
                            .font(.rowTitle)
                            .rowForeground(Palette.text)
                            .lineLimit(2)
                        if let event = lecture.event {
                            Text(event)
                                .font(.rowCaption)
                                .rowForeground(Palette.secondaryText)
                                .lineLimit(1)
                        }
                        if let played {
                            LecturePlayedBar(played: played)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let language {
                        LanguageTag(code: language)
                    }
                    LectureDuration(seconds: lecture.duration)
                }
                .padding(.vertical, 5)
                .frame(minHeight: 44)
            }
            // What the speaker glyph says to the eye.
            .accessibilityValue(isCurrent ? "Now playing" : "")

            LectureDownloadIndicator(topicID: topicID, lectureID: lecture.id, downloaded: downloaded,
                                     live: live, onDownload: onDownload, onStop: onStopDownload)
        }
        .nestedRowBackground()
    }
}

/// A lecture's length, right-aligned in a column as wide as "00:00", so the
/// lengths and the tags before them line up down the list.
private struct LectureDuration: View {
    let seconds: Double

    var body: some View {
        ZStack(alignment: .trailing) {
            Text(verbatim: "00:00").hidden()
            Text(formatTime(seconds))
        }
        .font(.rowDetail.monospacedDigit())
        .rowForeground(Palette.secondaryText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(formatTime(seconds))
    }
}

/// The download control: an arrow in a circle to fetch a lecture, the gold
/// ring filling while it comes in (tap its stop square to stop), nothing once
/// it's on the phone.
private struct LectureDownloadIndicator: View {
    let topicID: Int
    let lectureID: Int
    let downloaded: Bool
    @ObservedObject var live: DownloadProgress
    let onDownload: () -> Void
    let onStop: () -> Void

    var body: some View {
        Group {
            if downloaded {
                Color.clear
            } else if let progress = live.value(topicID, lectureID) {
                Button(action: onStop) {
                    DownloadRing(progress: progress)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop Download")
                .accessibilityValue("\(Int(progress * 100))%")
            } else {
                Button(action: onDownload) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 21, weight: .light))
                        .foregroundStyle(Palette.secondaryText)
                }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Download Lecture")
            }
        }
        .frame(width: 34, height: 29)
        // A 44pt target around the small glyph.
        .contentShape(Rectangle().inset(by: -8))
    }
}

/// Thin progress line under the lecture the listener is in. The live variant
/// observes only the clock, so the tick doesn't rebuild the whole topic page.
private struct LecturePlayedBar: View {
    let played: LecturePlayed

    var body: some View {
        switch played {
        case .live(let clock): LiveBar(clock: clock)
        case .fixed(let fraction): Bar(fraction: fraction)
        }
    }

    private struct LiveBar: View {
        @ObservedObject var clock: PlaybackClock
        var body: some View {
            Bar(fraction: clock.fraction)
        }
    }

    private struct Bar: View {
        let fraction: Double
        var body: some View {
            ClassicProgressBar(value: fraction, height: 7)
                .frame(maxWidth: 180)
        }
    }
}
