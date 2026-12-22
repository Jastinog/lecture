import Foundation
import UIKit

/// The catalog the app reads: lecturers, their topics and the lectures in them.
/// Views talk to `API.library`, the Django backend (`RemoteLibrary`).
protocol LibraryProviding {
    func groups() async throws -> [TopicGroup]
    /// The languages the catalog has lectures in, with how many.
    func languages() async throws -> [Language]
    /// Newest first. With `language`, only topics with lectures in it.
    func topics(group: TopicGroup?, page: Int, language: String?) async throws -> CatalogPage
    /// With `language`, only lecturers with lectures in it, counted over those.
    func lecturers(language: String?) async throws -> [Lecturer]
    func lecturer(id: Int) async throws -> LecturerPage
    /// With `language`, only topics with lectures in it, counted over those.
    func topics(lecturerID: Int, language: String?) async throws -> [Topic]
    /// A topic's page; for a negative id, the selection it stands for
    /// (`Selection.topicID`), which plays as a topic.
    func topicPage(id: Int) async throws -> TopicPage
    /// The lecturer's top-level selections. With `language`, only those with
    /// lectures in it, counted over those.
    func selections(lecturer: LecturerRef, language: String?) async throws -> [Selection]
    /// The selections in a folder selection, narrowed like `selections`.
    func selections(in folder: Selection, language: String?) async throws -> [Selection]
    /// With `language`, only what has lectures in it.
    func search(_ query: String, language: String?) async throws -> SearchResult
    /// Home's rows, narrowed like the lists.
    func home(language: String?) async throws -> HomeFeed
    /// Tells the backend a lecture was played, for "Trending". The server
    /// counts each listener once per lecture and day.
    func reportPlay(lectureID: Int) async throws
    /// Registers this phone's listener id; the token its requests carry from
    /// then on. `APIError.http(status: 409)` when the id is taken.
    func register(listener id: UUID, platform: String, appVersion: String) async throws -> String
    /// Sends this phone's changes; the other devices' since `request.since`.
    func sync(_ request: SyncRequest) async throws -> SyncResponse
    /// Deletes this listener on the server, with everything synced for them.
    func deleteListener() async throws
}

/// Home's rows from the backend, five cards each.
struct HomeFeed {
    /// The lectures played most lately, by everyone.
    var trending: [LectureHit] = []
    var newTopics: [Topic] = []
    /// The newest selections, of every lecturer.
    var selections: [Selection] = []
    /// One lecture a day, the same for everyone.
    var lectureOfTheDay: LectureHit?
}

/// What a search finds: lecturers by name, topics by title or lecturer, and
/// single lectures by title.
struct SearchResult {
    var lecturers: [Lecturer] = []
    var topics: [Topic] = []
    var lectures: [LectureHit] = []
    var isEmpty: Bool { lecturers.isEmpty && topics.isEmpty && lectures.isEmpty }
}

/// A lecture found by search, with the topic it belongs to.
struct LectureHit: Identifiable, Hashable {
    let lecture: Lecture
    let index: Int
    let topic: Topic
    var id: Int { lecture.id }
}

enum APIError: Error { case badURL, noData, parse, notFound, http(status: Int) }

extension Error {
    /// A request given up on, as opposed to one that failed.
    var isCancellation: Bool {
        self is CancellationError || (self as? URLError)?.code == .cancelled
    }
}

/// Single entry point to the data layer.
enum API {
    static let library: LibraryProviding = RemoteLibrary(baseURL: baseURL)

    /// The backend's root: `APIBaseURL` in Info.plist, set per configuration by
    /// the `API_BASE_URL` build setting (project.yml). Should that ever be
    /// missing, a release build still reads production, not this Mac.
    static let baseURL: URL = {
        guard let string = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
              let url = URL(string: string), url.host != nil
        else {
            #if DEBUG
            return URL(string: "http://127.0.0.1:8765")!
            #else
            return URL(string: "https://bhaktividya.intentio.pro")!
            #endif
        }
        return url
    }()
}

/// The topic groups, kept on the phone so Browse and the lecturer page have
/// them at once (and offline); refreshed from the backend on launch.
@MainActor
final class GroupStore: ObservableObject {
    static let shared = GroupStore()
    private let file = "groups.json"
    private let version = 1

    @Published private(set) var items: [TopicGroup] = []
    /// The last refresh failed (worth saying only while there are none to show).
    @Published private(set) var failed = false

    private init() { items = Store.load([TopicGroup].self, from: file) ?? [] }

    func refresh() async {
        failed = false
        do {
            let fresh = try await API.library.groups()
            guard fresh != items else { return }
            items = fresh
            Store.save(items, version: version, to: file)
        } catch {
            failed = !error.isCancellation
        }
    }
}

/// The languages the catalog has lectures in, kept on the phone like the
/// groups, and the one Home, the groups and search are narrowed to (nil for
/// all). Refreshed from the backend on launch.
@MainActor
final class CatalogLanguageStore: ObservableObject {
    static let shared = CatalogLanguageStore()
    private let file = "languages.json"
    private let version = 1
    private let choiceKey = "lecture.catalogLanguage"

    @Published private(set) var items: [Language] = []
    @Published private var chosen: String?

    private init() {
        items = Store.load([Language].self, from: file) ?? []
        chosen = UserDefaults.standard.string(forKey: choiceKey)
    }

    /// The chosen language, unless the catalog turns out not to have it.
    var language: String? {
        chosen.flatMap { code in items.isEmpty || items.contains { $0.code == code } ? code : nil }
    }

    func choose(_ language: String?) {
        chosen = language
        UserDefaults.standard.set(language, forKey: choiceKey)
    }

    func refresh() async {
        guard let fresh = try? await API.library.languages(), fresh != items else { return }
        items = fresh
        Store.save(items, version: version, to: file)
    }
}

/// The language the listener narrowed each lecturer to, remembered so their
/// page and their topics open in it next time. No entry means every language.
@MainActor
final class LanguageChoiceStore: ObservableObject {
    static let shared = LanguageChoiceStore()
    private let file = "language-choices.json"
    private let version = 1

    /// Language code by lecturer id (as a string, for the JSON).
    @Published private(set) var choices: [String: String] = [:]

    private init() { choices = Store.load([String: String].self, from: file) ?? [:] }

    func language(lecturerID: Int) -> String? { choices[String(lecturerID)] }

    /// The remembered language, if `available` has it (or isn't known yet);
    /// else every language.
    func language(lecturerID: Int, among available: [String]) -> String? {
        language(lecturerID: lecturerID).flatMap { available.isEmpty || available.contains($0) ? $0 : nil }
    }

    func set(_ language: String?, lecturerID: Int) {
        guard choices[String(lecturerID)] != language else { return }
        choices[String(lecturerID)] = language
        Store.save(choices, version: version, to: file)
        SyncEngine.shared.record(LanguageRecord(lecturerID: lecturerID, language: language,
                                                at: Date().timeIntervalSince1970), in: \.languages)
    }

    /// Every choice, by lecturer id, for a first sync.
    var all: [Int: String] {
        Dictionary(uniqueKeysWithValues: choices.compactMap { key, code in Int(key).map { ($0, code) } })
    }

    /// Choices made on the listener's other devices (nil is every language);
    /// not synced back.
    func apply(_ changes: [Int: String?]) {
        guard !changes.isEmpty else { return }
        for (lecturerID, language) in changes { choices[String(lecturerID)] = language }
        Store.save(choices, version: version, to: file)
    }
}

/// In-memory cache of topic pages (main-thread use only), so a reopened topic —
/// and the view rebuild when playback starts — renders instantly. Pages are
/// fetched again after a while, so lectures added since show up, and only the
/// most recent are kept (a topic can list thousands of lectures).
@MainActor
final class TopicCache {
    static let shared = TopicCache()
    private static let lifetime: TimeInterval = 10 * 60
    private static let capacity = 30
    private var pages: [Int: (page: TopicPage, at: Date)] = [:]

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.pages = [:] }
        }
    }

    func get(_ id: Int) -> TopicPage? { pages[id]?.page }

    /// The page for `id`: from memory while fresh, else fetched and cached; if
    /// that fails, the copy in memory, or a downloaded copy of the topic
    /// (lectures and cover, no page extras).
    func resolve(_ id: Int) async throws -> TopicPage {
        if let cached = pages[id], Date().timeIntervalSince(cached.at) < Self.lifetime { return cached.page }
        do {
            let page = try await API.library.topicPage(id: id)
            store(page, id: id)
            NetworkStatus.shared.showingSaved = false
            return page
        } catch {
            if let stale = pages[id]?.page, !error.isCancellation { return stale }
            if let saved = DownloadManager.shared.savedTopics[id], !error.isCancellation {
                NetworkStatus.shared.showingSaved = true
                return TopicPage(detail: saved, summary: Topic(saved), lecturer: nil, description: nil)
            }
            throw error
        }
    }
}

private extension TopicCache {
    func store(_ page: TopicPage, id: Int) {
        pages[id] = (page, Date())
        if pages.count > Self.capacity, let oldest = pages.min(by: { $0.value.at < $1.value.at }) {
            pages[oldest.key] = nil
        }
    }
}

extension Topic {
    /// A list card for a topic known only by its playable detail (a download).
    init(_ detail: TopicDetail) {
        self.init(id: detail.id, title: detail.title, ownCoverURL: detail.ownCoverURL,
                  lecturer: LecturerRef(id: detail.lecturerID ?? 0, name: detail.lecturer),
                  lecturesCount: detail.lectures.count, duration: detail.totalDuration)
    }
}

/// Whether screens show saved data because the network is down. Drives the
/// offline banner: set when a topic falls back to its downloaded copy, cleared
/// by the next page that loads.
@MainActor
final class NetworkStatus: ObservableObject {
    static let shared = NetworkStatus()
    @Published var showingSaved = false
    private init() {}
}
