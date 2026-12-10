import SwiftUI

/// A topic's status on the shelf.
enum ShelfStatus: String, Codable, CaseIterable, Identifiable {
    case want       // Хочу послушать
    case listening  // Слушаю
    case finished   // Прослушано
    case onHold     // Отложено

    var id: String { rawValue }

    var title: String {
        switch self {
        case .want: return String(localized: "Want to Listen")
        case .listening: return String(localized: "Listening")
        case .finished: return String(localized: "Finished")
        case .onHold: return String(localized: "On Hold")
        }
    }

    /// Fits a button or a segment: "Want to Listen" shortens to "Want".
    var shortTitle: String { self == .want ? String(localized: "Want", comment: "Short for Want to Listen") : title }
}

/// A topic on the shelf, persisted locally (UserDefaults). Newest first.
struct ShelfTopic: Codable, Identifiable, Hashable {
    /// The full topic card, so the shelf renders like the main list.
    var summary: Topic
    var status: ShelfStatus
    var addedAt: Double      // epoch seconds

    var id: Int { summary.id }

    fileprivate enum CodingKeys: String, CodingKey { case summary, status, addedAt }
}

extension ShelfTopic {
    /// Decodes old favorites (which had no `status`) into the shelf, defaulting
    /// them to "Want to Listen" so nothing is lost when the shelf replaces the old
    /// favorites list. In an extension so the memberwise initializer is still
    /// synthesized (used by `ShelfStore.setStatus`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        summary = try c.decode(Topic.self, forKey: .summary)
        status = try c.decodeIfPresent(ShelfStatus.self, forKey: .status) ?? .want
        addedAt = try c.decodeIfPresent(Double.self, forKey: .addedAt) ?? 0
    }
}

/// Local shelf store, mirroring `RecentsStore`'s UserDefaults pattern. Reuses the
/// old favorites key so existing favorites migrate in transparently.
@MainActor
final class ShelfStore: ObservableObject {
    static let shared = ShelfStore()
    private let legacyKey = "lecture.favorites"
    private let file = "shelf.json"
    private let version = 1

    @Published private(set) var items: [ShelfTopic] = [] {
        didSet { index = Dictionary(items.map { ($0.id, $0.status) },
                                    uniquingKeysWith: { first, _ in first }) }
    }
    // url → status index for O(1) lookups — every list row and shelf button
    // queries it on each render. (didSet keeps it in sync; init seeds it.)
    private var index: [Int: ShelfStatus] = [:]

    private init() {
        let loaded = load()
        items = loaded
        index = Dictionary(loaded.map { ($0.id, $0.status) },
                           uniquingKeysWith: { first, _ in first })
    }

    /// The topic's shelf status, or nil if it isn't on the shelf.
    func status(_ id: Int) -> ShelfStatus? { index[id] }

    /// Adds the topic (or updates its status) and moves it to the top.
    func setStatus(_ status: ShelfStatus, for topic: Topic) {
        let now = Date().timeIntervalSince1970
        let item = ShelfTopic(summary: topic, status: status, addedAt: now)
        items.removeAll { $0.id == topic.id }
        items.insert(item, at: 0)
        persist()
        SyncEngine.shared.record(ShelfRecord(item, at: now), in: \.shelf)
    }

    func remove(id: Int) {
        items.removeAll { $0.id == id }
        persist()
        SyncEngine.shared.remove([id], in: \.shelf, as: ShelfRecord.init(removing:at:))
    }

    /// Topics shelved, moved or removed on the listener's other devices; not
    /// synced back.
    func apply(saved: [ShelfTopic], removed: Set<Int>) {
        guard !saved.isEmpty || !removed.isEmpty else { return }
        let replaced = removed.union(saved.map(\.id))
        items = (items.filter { !replaced.contains($0.id) } + saved).sorted { $0.addedAt > $1.addedAt }
        persist()
    }

    /// Auto-advances the status from playback progress, but only for topics already
    /// on the shelf — the shelf stays curated (history records everything played).
    /// Want → Listening when playback starts; anything → Finished near the end.
    func applyProgress(id: Int, fraction: Double) {
        guard let current = index[id] else { return }
        let next: ShelfStatus?
        if PlaybackMath.isFinished(fraction) {
            next = current == .finished ? nil : .finished
        } else {
            next = current == .want ? .listening : nil
        }
        guard let next, let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].status = next
        persist()
        SyncEngine.shared.record(ShelfRecord(items[i], at: Date().timeIntervalSince1970), in: \.shelf)
    }

    private func persist() { Store.save(items, version: version, to: file) }
    private func load() -> [ShelfTopic] {
        Store.loadOrMigrate([ShelfTopic].self, legacyKey: legacyKey,
                            version: version, file: file, default: [])
    }
}

/// The shelf's statuses for a topic in an action sheet: the others to move it
/// to, and "Remove from Shelf" when it's on the shelf. The topic row's long press
/// and the topic page's shelf button both offer it.
enum ShelfActions {
    @MainActor static func show(for topic: Topic) {
        let shelf = ShelfStore.shared
        let current = shelf.status(topic.id)
        let moves = ShelfStatus.allCases.filter { $0 != current }.map { status in
            SheetAction(title: status.title) { shelf.setStatus(status, for: topic) }
        }
        let remove: [SheetAction] = current == nil ? [] : [.destructive(String(localized: "Remove from Shelf")) { shelf.remove(id: topic.id) }]
        ActionSheets.shared.show(topic.title, moves + remove)
    }
}
