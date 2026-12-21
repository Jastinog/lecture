import Foundation

/// Settings › Delete My Data: the listener goes from the server with
/// everything synced for them, and from this phone their listening data —
/// history, positions, the calendar, bookmarks, the shelf, pins, chosen
/// languages, per-topic speeds and searches. Downloads and the app's
/// settings stay. The app then carries on as a new listener.
@MainActor
enum DataDeletion {
    static func deleteEverything() async throws {
        if Account.shared.token != nil {
            try await API.library.deleteListener()
        }
        // First, so it doesn't save the position again afterwards.
        AudioPlayer.shared.stop()

        RecentsStore.shared.clear()
        BookmarkStore.shared.apply(saved: [], removed: Set(BookmarkStore.shared.items.map(\.id)))
        ShelfStore.shared.apply(saved: [], removed: Set(ShelfStore.shared.items.map(\.id)))
        PinStore.shared.apply(saved: [], removed: Set(PinStore.shared.items.map(\.id)))
        LanguageChoiceStore.shared.apply(LanguageChoiceStore.shared.all.mapValues { _ -> String? in nil })
        AudioPlayer.shared.applySynced(rates: AudioPlayer.shared.topicRates.mapValues { _ -> Double? in nil },
                                       defaultRate: nil)
        SearchHistoryStore.shared.clear()

        // The removals above queued for sending: there's no one to send them to.
        SyncEngine.shared.reset()
        Account.shared.startOver()
    }
}
