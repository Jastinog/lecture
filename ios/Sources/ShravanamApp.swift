import SwiftUI
import UIKit

@main
struct ShravanamApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Roomier URL cache so covers seen before still show offline.
        URLCache.shared = URLCache(memoryCapacity: 32 << 20, diskCapacity: 300 << 20)
        ClassicAppearance.apply()
        ClassicTransitions.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Palette.accent)
                .font(.app(.body))
                // Text grows with the reader's size up to the largest standard
                // one; past it the classic rows and bars would no longer hold.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                // Light, dark or the phone's, set on the window so UIKit's
                // bars follow along with the views.
                .onAppear {
                    ThemeStore.shared.apply()
                    // Starts following the player, for the record's crackle.
                    _ = VinylAmbience.shared
                }
        }
    }
}

/// Bridges UIKit's background-URLSession callback into the download manager so
/// finished offline downloads are committed when iOS relaunches the app.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        // Delegate methods run on the main thread.
        MainActor.assumeIsolated {
            DownloadManager.shared.handleBackgroundEvents(session: identifier, completionHandler: completionHandler)
        }
    }
}

/// The top-level sections. Single source of truth for each section's
/// label and root stack.
enum SidebarTab: String, CaseIterable, Identifiable {
    case home, lecturers, downloads, history, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:      return String(localized: "Home")
        case .lecturers: return String(localized: "Lecturers")
        case .downloads: return String(localized: "Downloads")
        case .history:   return String(localized: "History")
        case .settings:  return String(localized: "Settings")
        }
    }

    /// The tab's icon: UIKit's own iOS 6 templates where one fits, else drawn.
    /// The tab's glyph (SF Symbols, drawn light).
    var symbol: String {
        switch self {
        case .home:      return "house"
        case .lecturers: return "person"
        case .downloads: return "arrow.down.to.line"
        case .history:   return "clock"
        case .settings:  return "gearshape"
        }
    }

    var icon: TabIcon {
        switch self {
        case .home:      return .home
        case .lecturers: return .lecturer
        case .downloads: return .classic("TabDownloads")
        case .history:   return .classic("TabHistory")
        case .settings:  return .gear
        }
    }

    /// The section's persistent navigation router.
    @MainActor var router: NavRouter {
        switch self {
        case .home:      return TabRouter.home
        case .lecturers: return TabRouter.lecturers
        case .downloads: return TabRouter.downloads
        case .history:   return TabRouter.history
        case .settings:  return TabRouter.settings
        }
    }
}

struct RootView: View {
    @StateObject private var player = AudioPlayer.shared
    @State private var selection: SidebarTab = .home
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .environmentObject(player)
            .overlay { ActionSheetHost() }
            .overlay { AlertHost() }
            .task {
                Account.shared.start()
                SyncEngine.shared.sync()
                async let groups: Void = GroupStore.shared.refresh()
                async let languages: Void = CatalogLanguageStore.shared.refresh()
                _ = await (groups, languages)
            }
            // Coming back picks up what other devices changed; leaving sends
            // what changed here.
            #if DEBUG
            .task { await DebugLaunch.run(selection: $selection, player: player) }
            #endif
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active: SyncEngine.shared.sync()
                case .background: SyncEngine.shared.syncInBackground()
                default: break
                }
            }
            // A lecture that won't play says so wherever the listener is.
            .onChange(of: player.playbackError) { _, error in
                guard let error else { return }
                Alerts.shared.show(String(localized: "Can’t Play"), message: error, [
                    AlertButton(title: String(localized: "OK")) { player.playbackError = nil },
                    AlertButton(title: String(localized: "Try Again"), isDefault: true) { player.play() },
                ])
            }
    }

    /// The navigation stack for one section — its persistent router plus its root
    /// view. Each router is a singleton (`TabRouter`),
    /// so an open topic page survives the stack being torn down and remounted.
    @ViewBuilder
    func rootStack(for tab: SidebarTab) -> some View {
        RoutedStack(router: tab.router) {
            switch tab {
            case .home:      HomeView().libraryDestinations()
            case .lecturers: LecturersView().libraryDestinations()
            case .downloads: DownloadsView()
            case .history:   HistoryView()
            case .settings:  SettingsView()
            }
        }
    }
}

// MARK: - iOS shell (classic tab bar)

extension RootView {
    /// Every section's stack stays mounted (only the selected one is visible), so
    /// switching tabs keeps scroll positions and open pages, like a real tab bar.
    /// While a lecture is loaded, a mini player rides over the tab bar; a tap
    /// on it pushes the player. The keyboard slides over the tab bar.
    ///
    /// The bar lies over the stacks, which keep clear of it through their safe
    /// area (`TabBarTracker.barHeight`), so hiding it never resizes a screen; it slides
    /// with the screen it belongs to (`TabBarTracker`).
    var content: some View {
        ZStack(alignment: .bottom) {
            ForEach(SidebarTab.allCases) { tab in
                let visible = selection == tab
                rootStack(for: tab)
                    .opacity(visible ? 1 : 0)
                    .allowsHitTesting(visible)
                    .accessibilityHidden(!visible)
            }
            TabBarOverlay(selection: $selection)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// The tab bar where `TabBarTracker` puts it — the only view redrawn as it
/// follows a screen frame by frame. The offline strip rides on it, clear of
/// the player's controls.
private struct TabBarOverlay: View {
    @Binding var selection: SidebarTab
    @ObservedObject private var tracker = TabBarTracker.shared
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        Group {
            if !tracker.hidden {
                VStack(spacing: 0) {
                    OfflineBanner()
                    if player.topic != nil {
                        MiniPlayerBar { selection.router.push(NowPlayingRoute()) }
                    }
                    ClassicTabBar(selection: $selection) { $0.router.popToRoot() }
                }
                .offset(x: tracker.offset)
            }
        }
        // Screens keep clear of the mini player while it shows.
        .onChange(of: player.topic != nil, initial: true) { _, shown in
            tracker.setMiniPlayer(shown)
        }
    }
}

#if DEBUG
/// Opens a screen at launch for screenshots, from launch arguments:
/// `-debugTab lecturers` picks a tab; `-debugOpen topic:45`, `lecturer:1`,
/// `play:45`, `search`, `calendar` or `new` opens a page on it.
@MainActor
private enum DebugLaunch {
    private static let starter = LectureStarter()

    static func run(selection: Binding<SidebarTab>, player: AudioPlayer) async {
        let defaults = UserDefaults.standard
        if let tab = defaults.string(forKey: "debugTab").flatMap(SidebarTab.init(rawValue:)) {
            selection.wrappedValue = tab
        }
        guard let open = defaults.string(forKey: "debugOpen") else { return }
        let router = selection.wrappedValue.router
        let parts = open.split(separator: ":").map(String.init)
        let id = parts.count > 1 ? Int(parts[1]) : nil
        try? await Task.sleep(for: .milliseconds(600))
        switch parts[0] {
        case "topic":
            if let id, let page = try? await TopicCache.shared.resolve(id) { router.push(page.detail) }
        case "lecturer":
            if let id { router.push(LecturerRef(id: id, name: "")) }
        case "play":
            if let id { starter.play("debug", topicID: id, lectureID: nil, player: player, router: router) }
        case "search": router.push(SearchRoute())
        case "calendar": router.push(ListeningCalendarRoute())
        case "new": router.push(NewTopicsRoute())
        default: break
        }
    }
}
#endif
