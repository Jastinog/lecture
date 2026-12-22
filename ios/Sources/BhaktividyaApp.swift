import SwiftUI
import UIKit

@main
struct BhaktividyaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Roomier URL cache so covers seen before still show offline.
        URLCache.shared = URLCache(memoryCapacity: 32 << 20, diskCapacity: 300 << 20)
        // Strings come from the chosen language before anything is drawn.
        _ = LanguageStore.shared
        ClassicAppearance.apply()
    }

    var body: some Scene {
        WindowGroup {
            LanguageRoot()
                .tint(Palette.accent)
                .font(.app(.body))
                // Text grows with the reader's size up to the largest standard
                // one; past it the classic rows and bars would no longer hold.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                // Dark only, set on the window so UIKit's bars and sheets
                // follow along with the views.
                .preferredColorScheme(.dark)
                .onAppear {
                    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                        for window in scene.windows { window.overrideUserInterfaceStyle = .dark }
                    }
                    // Starts following the player, for the record's crackle.
                    _ = VinylAmbience.shared
                }
        }
    }
}

/// The app in its chosen language, drawn afresh when it changes.
private struct LanguageRoot: View {
    @ObservedObject private var languages = LanguageStore.shared

    var body: some View {
        RootView().appLanguage(languages.language)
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

    /// The tab's glyph (SF Symbols; the tab bar fills the selected one).
    var symbol: String {
        switch self {
        case .home:      return "house"
        case .lecturers: return "person.2"
        case .downloads: return "arrow.down.circle"
        case .history:   return "clock.arrow.circlepath"
        case .settings:  return "gearshape"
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
    /// Kept across the redraw a language switch makes, so Settings stays open.
    @State private var selection: SidebarTab = RootView.lastSelection
    private static var lastSelection = SidebarTab.home
    @ObservedObject private var visibility = TabBarVisibility.shared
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
                case .active:
                    // A launch before first unlock had no keychain: register now.
                    Account.shared.start()
                    SyncEngine.shared.sync()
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

// MARK: - Tab bar

extension RootView {
    /// The system tab bar (Liquid Glass), glyphs only. Every section's stack
    /// stays mounted, so switching tabs keeps scroll positions and open pages;
    /// tapping the selected tab again pops it to its root. While a lecture is
    /// loaded, the mini player rides on the bar as its bottom accessory.
    @ViewBuilder var content: some View {
        if #available(iOS 26.1, *) {
            tabs(miniPlayerOverContent: false)
                .tabBarMinimizeBehavior(.onScrollDown)
                // The native header: content fades under the bars in a soft blur.
                .scrollEdgeEffectStyle(.soft, for: .all)
                .tabViewBottomAccessory(isEnabled: showsMiniPlayer) {
                    MiniPlayerAccessory { selection.router.push(NowPlayingRoute()) }
                }
        } else {
            // Before iOS 26 the bar has no accessory: the mini player floats
            // over each section, just above the bar.
            tabs(miniPlayerOverContent: true)
        }
    }

    private var showsMiniPlayer: Bool { player.topic != nil && visibility.showsAccessory }

    private func tabs(miniPlayerOverContent: Bool) -> some View {
        TabView(selection: $selection) {
            ForEach(SidebarTab.allCases) { tab in
                Tab(value: tab) {
                    rootStack(for: tab)
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            VStack(spacing: 0) {
                                OfflineBanner()
                                if miniPlayerOverContent && showsMiniPlayer {
                                    FloatingMiniPlayer { selection.router.push(NowPlayingRoute()) }
                                }
                            }
                        }
                } label: {
                    Image(systemName: tab.symbol)
                        .accessibilityLabel(tab.title)
                }
            }
        }
        .onChange(of: selection) { _, tab in Self.lastSelection = tab }
    }
}

#if DEBUG
/// Opens a screen at launch for screenshots, from launch arguments:
/// `-debugTab lecturers` picks a tab; `-debugOpen topic:45`, `lecturer:1`,
/// `play:45`, `search`, `calendar` or `new` opens a page on it;
/// `-debugLanguage ru` switches the language two seconds in; `-debugScroll
/// 400` scrolls the list on screen down that far; `-debugClosePlayer YES`
/// closes the player `play:` opened, for the mini player.
@MainActor
private enum DebugLaunch {
    private static let starter = LectureStarter()

    static func run(selection: Binding<SidebarTab>, player: AudioPlayer) async {
        let defaults = UserDefaults.standard
        if let tab = defaults.string(forKey: "debugTab").flatMap(SidebarTab.init(rawValue:)) {
            selection.wrappedValue = tab
        }
        if let code = defaults.string(forKey: "debugLanguage"), let language = AppLanguage(rawValue: code) {
            // Switches in place, after launch, as the Settings picker does.
            try? await Task.sleep(for: .seconds(2))
            LanguageStore.shared.choose(language)
        }
        guard let open = defaults.string(forKey: "debugOpen") else { return }
        let router = selection.wrappedValue.router
        let parts = open.split(separator: ":").map(String.init)
        let id = parts.count > 1 ? Int(parts[1]) : nil
        try? await Task.sleep(for: .milliseconds(600))
        switch parts.first {
        case "topic":
            if let id, let page = try? await TopicCache.shared.resolve(id) { router.push(page.detail) }
        case "lecturer":
            if let id { router.push(LecturerRef(id: id, name: "")) }
        case "play":
            if let id { starter.play("debug", topicID: id, lectureID: nil, player: player, router: router) }
            // `-debugClosePlayer YES` leaves the lecture playing in the mini player.
            if defaults.bool(forKey: "debugClosePlayer") {
                try? await Task.sleep(for: .seconds(4))
                router.popToRoot()
            }
        case "search": router.push(SearchRoute())
        case "calendar": router.push(ListeningCalendarRoute())
        case "new": router.push(NewTopicsRoute())
        default: break
        }
        if let y = defaults.object(forKey: "debugScroll") as? Double ?? Double(defaults.string(forKey: "debugScroll") ?? "") {
            try? await Task.sleep(for: .seconds(3))
            scrollVisibleList(by: y)
        }
    }

    /// Scrolls the largest visible scroll view on screen down by `y` points.
    private static func scrollVisibleList(by y: Double) {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        var best: UIScrollView?
        func visit(_ view: UIView) {
            if let scroll = view as? UIScrollView, !view.isHidden, view.alpha > 0.01, view.window != nil,
               scroll.contentSize.height > scroll.bounds.height {
                let frame = scroll.convert(scroll.bounds, to: window)
                if frame.intersects(window.bounds), frame.height * frame.width > (best.map { $0.bounds.height * $0.bounds.width } ?? 0) {
                    best = scroll
                }
            }
            view.subviews.forEach(visit)
        }
        visit(window)
        guard let best else { return }
        let top = -best.adjustedContentInset.top
        best.setContentOffset(CGPoint(x: 0, y: min(top + y, best.contentSize.height - best.bounds.height + best.adjustedContentInset.bottom)), animated: true)
    }
}
#endif
