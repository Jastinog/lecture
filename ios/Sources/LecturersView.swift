import SwiftUI

/// Loading state shared by the lists, and the one place stale results are
/// dropped: a reset supersedes whatever is in flight, and its results are
/// ignored when they land.
@MainActor
class PagedLoader: ObservableObject {
    @Published private(set) var loading = false
    @Published private(set) var loadingMore = false
    @Published var error: String?

    /// Bumped by every reset; a fetch whose generation is stale is ignored.
    private var generation = 0

    /// Runs `fetch` and hands its outcome to `apply`, unless a reset has
    /// superseded it meanwhile.
    func load<Page>(reset: Bool, _ fetch: () async throws -> Page,
                    apply: (Result<Page, Error>) -> Void) async {
        if reset { generation += 1 }
        let gen = generation
        error = nil
        if reset { loading = true; loadingMore = false } else { loadingMore = true }
        let result: Result<Page, Error>
        do { result = .success(try await fetch()) } catch { result = .failure(error) }
        guard gen == generation else { return }
        // Left before it came back (the view went away): not an error to show.
        if case .failure(let error) = result, error.isCancellation {
            loading = false; loadingMore = false
            return
        }
        apply(result)
        loading = false; loadingMore = false
    }
}

/// Route to the lecturers directory.
struct LecturersRoute: Hashable {}

@MainActor
final class LecturersViewModel: PagedLoader {
    @Published private(set) var items: [Lecturer] = []
    /// The catalog language the list was loaded in.
    private(set) var language: String?

    func reload() { Task { await refresh() } }

    /// Awaitable reload for pull-to-refresh.
    func refresh() async {
        let language = CatalogLanguageStore.shared.language
        self.language = language
        await load(reset: true, { try await API.library.lecturers(language: language) }) { result in
            switch result {
            case .success(let lecturers): items = lecturers
            case .failure: error = String(localized: "Couldn’t load the lecturers")
            }
        }
    }
}

/// Every lecturer, one section per level of the line, pinned ones on top;
/// narrowed to the catalog language when one is chosen (pins stay).
struct LecturersView: View {
    @StateObject private var vm = LecturersViewModel()
    @ObservedObject private var pins = PinStore.shared
    @ObservedObject private var languages = CatalogLanguageStore.shared

    var body: some View {
        List {
            if languages.items.count > 1 {
                Section {
                    CatalogLanguagePicker()
                        .padding(.vertical, 10)
                        .listRowSeparator(.hidden)
                        .plainRow()
                }
            }

            if !pins.items.isEmpty {
                Section {
                    ForEach(pins.items.indexed, id: \.element.id) { i, pin in
                        RowLink(value: pin.ref) { PersonRow(name: pin.name, photo: pin.photoURL) }
                            .classicSwipeButton(String(localized: "Unpin"), id: "pin\(pin.id)", tint: .blue) {
                                pins.unpin(id: pin.id)
                            }
                            .zebraRow(i)
                    }
                    .plainRow()
                } header: {
                    PlainSectionHeader(title: String(localized: "Pinned"))
                }
            }

            if vm.loading && vm.items.isEmpty {
                HStack { Spacer(); ClassicSpinner(); Spacer() }.plainRow()
            } else if let error = vm.error, vm.items.isEmpty {
                ErrorRetryRow(message: error) { vm.reload() }.plainRow()
            }

            ForEach(LecturerLevel.allCases) { level in
                let lecturers = vm.items.filter { $0.level == level }
                if !lecturers.isEmpty {
                    Section {
                        ForEach(lecturers.indexed, id: \.element.id) { i, lecturer in
                            RowLink(value: lecturer) { LecturerRow(lecturer: lecturer) }
                                .classicSwipeButton(pins.isPinned(lecturer.id) ? String(localized: "Unpin") : String(localized: "Pin"),
                                                    id: lecturer.id, tint: .blue) {
                                    pins.toggle(lecturer)
                                }
                                .zebraRow(i)
                        }
                        .plainRow()
                    } header: {
                        PlainSectionHeader(title: level.sectionTitle)
                    }
                }
            }
        }
        // Pinning must not animate the list reflow.
        .animation(nil, value: pins.items)
        .classicSwipeList()
        .listStyle(.plain)
        .plainBackground()
        .rootNavigationTitle("Lecturers")
        .navigationBarTitleDisplayMode(.inline)
        .classicRefreshable { await vm.refresh() }
        // Loads at first, and again whenever the catalog language changes.
        .task(id: languages.language) {
            if vm.items.isEmpty || vm.language != languages.language { await vm.refresh() }
        }
    }
}

/// A person in a list: the photo, then the name in bold and an optional grey
/// line of facts.
struct PersonRow: View {
    let name: String
    let photo: URL?
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            PersonPhoto(url: photo)
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.rowTitle)
                    .rowForeground(Palette.text)
                    .lineLimit(1)
                if let detail {
                    Text(detail)
                        .font(.rowDetail)
                        .rowForeground(Palette.secondaryText)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// A lecturer with "12 topics · 290 lectures" under the name.
struct LecturerRow: View {
    let lecturer: Lecturer

    var body: some View {
        PersonRow(name: lecturer.name, photo: lecturer.photoURL, detail: lecturer.facts)
    }
}

extension Lecturer {
    /// "12 topics · 290 lectures", grey text with no badges, as iOS 6 put facts.
    var facts: String? {
        let parts = [topicsCount > 0 ? String(localized: "\(topicsCount) topics") : nil,
                     lecturesCount > 0 ? String(localized: "\(lecturesCount) lectures") : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - Lecturer page

/// A lecturer's page: a Contacts card on the pinstripe (photo, name, level,
/// counts, pin), the biography, the languages to choose from when there are
/// several, then their topics under one band per group.
struct LecturerView: View {
    private let id: Int
    @State private var lecturer: Lecturer?
    /// Every language the lecturer has lectures in, with how many.
    @State private var languages: [Language] = []
    /// The topics as fetched per language ("" for all), so switching back is instant.
    @State private var topicsByLanguage: [String: [Topic]] = [:]
    /// The lecturer's top-level selections, per language like the topics.
    @State private var selectionsByLanguage: [String: [Selection]] = [:]
    @State private var loading = true
    @State private var failed = false
    @ObservedObject private var choices = LanguageChoiceStore.shared
    private let fallbackName: String
    /// Whether the bar shows the name: once the header's name is scrolled under it.
    @State private var titleShown = false
    private static let titleShownAfter: CGFloat = 200

    init(lecturer: Lecturer) {
        id = lecturer.id
        fallbackName = lecturer.name
        _lecturer = State(initialValue: lecturer)
    }

    init(ref: LecturerRef) {
        id = ref.id
        fallbackName = ref.name
    }

    /// The language the page is narrowed to: the one last chosen here, unless
    /// the lecturer turns out not to have it.
    private var language: String? { choices.language(lecturerID: id, among: languages.map(\.code)) }

    /// The topics in the chosen language. Until they come, the topics already
    /// here that have it, so a switch shows at once.
    private var topics: [Topic] {
        if let fetched = topicsByLanguage[language ?? ""] { return fetched }
        guard let language else { return [] }
        return (topicsByLanguage[""] ?? []).filter { $0.languages.contains(language) }
    }

    /// The lecturer with the counts of the chosen language.
    private var shownLecturer: Lecturer? {
        guard var shown = lecturer, let language else { return lecturer }
        shown.lecturesCount = languages.first { $0.code == language }?.lecturesCount ?? shown.lecturesCount
        if topicsByLanguage[language] != nil { shown.topicsCount = topics.count }
        return shown
    }

    /// The lecturer's topics by group, in the catalog's group order.
    private var sections: [(group: String, topics: [Topic])] {
        let other = String(localized: "Other", comment: "Topics outside any group")
        let byGroup = Dictionary(grouping: topics) { $0.group?.name ?? other }
        let known = GroupStore.shared.items.map(\.name)
        // Groups not (yet) known locally keep the order the topics came in.
        var unknown: [String] = []
        for topic in topics {
            let name = topic.group?.name ?? other
            if !known.contains(name), !unknown.contains(name) { unknown.append(name) }
        }
        let order = known + unknown.filter { $0 != other } + [other]
        return order.compactMap { name in byGroup[name].map { (name, $0) } }
    }

    var body: some View {
        List {
            Section {
                LecturerHeader(lecturer: shownLecturer, fallbackName: fallbackName)
                    .bareRow()
            }

            if let bio = lecturer?.bio, !bio.isEmpty {
                Section {
                    TopicDescription(text: bio)
                        .padding(.vertical, 10)
                        .listRowSeparator(.hidden)
                        .plainRow()
                } header: {
                    PlainSectionHeader(title: String(localized: "Biography"))
                }
            }

            if languages.count > 1 {
                LanguageSwitcher(languages: languages, lecturerID: id, selection: language)
            }

            if loading && topics.isEmpty {
                HStack { Spacer(); ClassicSpinner(); Spacer() }.plainRow()
            } else if failed && topics.isEmpty {
                ErrorRetryRow(message: String(localized: "Couldn’t load the topics")) {
                    Task { await loadTopics(language) }
                }.plainRow()
            }

            if let selections = selectionsByLanguage[language ?? ""], !selections.isEmpty {
                Section {
                    ForEach(selections.indexed, id: \.element.id) { i, selection in
                        SelectionRow(selection: selection).zebraRow(i)
                    }
                    .plainRow()
                } header: {
                    PlainSectionHeader(title: String(localized: "Selections"))
                }
            }

            ForEach(sections, id: \.group) { section in
                Section {
                    ForEach(section.topics.indexed, id: \.element.id) { i, topic in
                        TopicRow(topic: topic).zebraRow(i)
                    }
                    .plainRow()
                } header: {
                    PlainSectionHeader(title: section.group)
                }
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(0)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectHidden(true, for: .top)
        .background { LecturerGlow(url: shownLecturer?.photoURL) }
        .topicRowsOmit(.lecturer)
        // The name shows in the bar once the header's own has scrolled away.
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > Self.titleShownAfter
        } action: { _, shown in
            withAnimation(.easeOut(duration: 0.2)) { titleShown = shown }
        }
        .navigationTitle(lecturer?.name ?? fallbackName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ClassicTitle(lecturer?.name ?? fallbackName).opacity(titleShown ? 1 : 0)
            }
            if let lecturer {
                ClassicToolbarItem(.trailing) { PinBarButton(lecturer: lecturer) }
            }
        }
        .task { await loadLecturer() }
        .task(id: language) { await loadTopics(language) }
        .task(id: language) { await loadSelections(language) }
    }

    /// Fetches the selections in `language` (all for nil), once per language.
    /// Without them the page is still whole, so a failure just leaves them out.
    private func loadSelections(_ language: String?) async {
        let key = language ?? ""
        guard selectionsByLanguage[key] == nil else { return }
        let ref = LecturerRef(id: id, name: lecturer?.name ?? fallbackName)
        if let selections = try? await API.library.selections(lecturer: ref, language: language) {
            selectionsByLanguage[key] = selections
        }
    }

    private func loadLecturer() async {
        guard let page = try? await API.library.lecturer(id: id) else { return }
        lecturer = page.lecturer
        languages = page.languages
    }

    /// Fetches the topics in `language` (all for nil), once per language.
    private func loadTopics(_ language: String?) async {
        let key = language ?? ""
        guard topicsByLanguage[key] == nil else { return }
        loading = true
        failed = false
        do {
            topicsByLanguage[key] = try await API.library.topics(lecturerID: id, language: language)
        } catch {
            if !error.isCancellation { failed = true }
        }
        // A switch to another language cancelled this run, and the new one is loading.
        if !Task.isCancelled { loading = false }
    }
}

/// The lecturer's photo blurred into soft colour behind the head, fading
/// into the stage.
private struct LecturerGlow: View {
    let url: URL?
    @StateObject private var tint = CoverTint()

    var body: some View {
        GeometryReader { geo in
            BlurredCover(url: url, color: tint.color)
                .overlay { Color.black.opacity(0.3) }
                .frame(height: geo.size.height * 0.5 + geo.safeAreaInsets.top)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                             .init(color: .black, location: 0.4),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
        }
        .background(Palette.background.ignoresSafeArea())
        .onChange(of: url, initial: true) { _, url in tint.load(url) }
    }
}

/// The page's head: the photo round and centred, the name heavy under it, the
/// level, and the counts as figures.
private struct LecturerHeader: View {
    let lecturer: Lecturer?
    let fallbackName: String

    var body: some View {
        VStack(spacing: 12) {
            CoverImage(url: lecturer?.photoURL, size: 148, corner: 74, placeholder: .person)
                .overlay { Circle().strokeBorder(.white.opacity(0.1), lineWidth: 0.5) }
                .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
                .padding(.bottom, 4)
            VStack(spacing: 4) {
                Text(lecturer?.name ?? fallbackName)
                    .font(.app(.title2, weight: .heavy))
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                if let level = lecturer?.level {
                    Text(level.title).font(.app(.subheadline, weight: .semibold)).foregroundStyle(Palette.accent)
                }
            }
            if let lecturer {
                HStack(spacing: 0) {
                    figure("\(lecturer.topicsCount)", String(localized: "Topics"))
                    figure("\(lecturer.lecturesCount)", String(localized: "Lectures"))
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, RowMetrics.margin)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.app(.callout, weight: .bold).monospacedDigit())
                .foregroundStyle(Palette.text)
            Text(label.lowercased())
                .font(.app(.caption))
                .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Pins the lecturer to the top of Lecturers, or unpins them: a pin in the bar,
/// filled while pinned.
private struct PinBarButton: View {
    let lecturer: Lecturer
    @ObservedObject private var pins = PinStore.shared

    var body: some View {
        let pinned = pins.isPinned(lecturer.id)
        Button { pins.toggle(lecturer) } label: {
            Image(systemName: pinned ? "pin.fill" : "pin")
                .barGlyph()
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pinned ? String(localized: "Unpin") : String(localized: "Pin to Lecturers"))
    }
}
