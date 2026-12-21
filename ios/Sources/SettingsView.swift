import SwiftUI

struct SettingsView: View {
    @ObservedObject private var player = AudioPlayer.shared
    @ObservedObject private var recents = RecentsStore.shared
    @ObservedObject private var dl = DownloadManager.shared
    @ObservedObject private var vinyl = VinylAmbience.shared
    @ObservedObject private var languages = LanguageStore.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        GroupedList {
            languageSection
            playbackSection
            downloadsSection
            dataSection
            aboutSection
        }
        .rootNavigationTitle("Settings")
        .libraryDestinations()
        .navigationDestination(for: VinylSoundRoute.self) { _ in
            VinylSoundView().classicBackButton()
        }
    }

    private var languageSection: some View {
        GroupedSection(String(localized: "General")) {
            PickerRow(title: String(localized: "Language"), options: AppLanguage.allCases, label: \.name,
                      selection: languages.language, pick: { languages.choose($0) })
        }
    }

    private var playbackSection: some View {
        GroupedSection(String(localized: "Playback"),
                       footer: String(localized: "After a pause of more than 30 seconds, the topic rewinds 10–30 seconds so it’s easier to pick up the thread.")) {
            PickerRow(title: String(localized: "Default Speed"), options: AudioPlayer.ratePresets,
                      label: AudioPlayer.rateLabel, selection: player.defaultRate,
                      pick: player.setDefaultRate)
            PickerRow(title: String(localized: "Skip Back"), options: AudioPlayer.skipSteps,
                      label: { String(localized: "\(Int($0)) s") }, selection: player.skipBack,
                      pick: { player.setSkip(back: $0) })
            PickerRow(title: String(localized: "Skip Forward"), options: AudioPlayer.skipSteps,
                      label: { String(localized: "\(Int($0)) s") }, selection: player.skipForward,
                      pick: { player.setSkip(forward: $0) })
            RowLink(value: VinylSoundRoute()) {
                ValueRow(title: String(localized: "Vinyl Sound"),
                         value: vinyl.isOn ? vinyl.sound.title : String(localized: "Off"))
            }
            // Last, right over the footnote that explains it.
            Toggle("Rewind After Pause", isOn: Binding(
                get: { player.smartRewind }, set: { player.setSmartRewind($0) }))
        }
    }

    private var downloadsSection: some View {
        GroupedSection(String(localized: "Downloads"),
                       footer: dl.cellularAllowed ? nil : String(localized: "Lectures download only over Wi-Fi.")) {
            Toggle("Use Cellular Data", isOn: Binding(
                get: { dl.cellularAllowed }, set: { dl.setCellularAllowed($0) }))
        }
    }

    private var dataSection: some View {
        GroupedSection(String(localized: "Data"),
                       footer: dl.library.isEmpty ? nil : String(localized: "\(dl.library.count) topics downloaded, \(formatBytes(dl.totalSize))")) {
            GroupedActionRow(title: String(localized: "Clear History")) { recents.clear() }
                .disabled(recents.items.isEmpty)
            GroupedActionRow(title: String(localized: "Delete All Downloads"),
                             message: String(localized: "All downloaded topics will be removed from this phone.")) {
                for topic in dl.library { dl.deleteTopic(topic.id) }
            }
            .disabled(dl.library.isEmpty)
            GroupedActionRow(title: String(localized: "Delete My Data"),
                             message: String(localized: "Your history, listening positions and calendar, bookmarks, shelf and pinned lecturers will be erased from this phone and from the server. Downloads stay.")) {
                deleteMyData()
            }
        }
    }

    private func deleteMyData() {
        Task {
            do {
                try await DataDeletion.deleteEverything()
            } catch {
                Alerts.shared.show(String(localized: "Can’t Delete Data"),
                                   message: String(localized: "Check your internet connection and try again."),
                                   [AlertButton(title: String(localized: "OK"), isDefault: true)])
            }
        }
    }

    private var aboutSection: some View {
        GroupedSection(String(localized: "About")) {
            ValueRow(title: String(localized: "Version"), value: appVersion)
            webPageRow(String(localized: "Privacy Policy"), path: "privacy/")
            webPageRow(String(localized: "Support"), path: "support/")
        }
    }

    /// A page of the app's site, in Safari, in the app's language.
    private func webPageRow(_ title: String, path: String) -> some View {
        RowButton(disclosure: true, action: {
            var url = API.baseURL.appending(path: path)
            url.append(queryItems: [URLQueryItem(name: "lang", value: AppLanguage.current.rawValue)])
            openURL(url)
        }) {
            Text(title)
                .font(.groupedLabel)
                .rowForeground(Palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(v) (\(b))"
    }
}

/// The languages the app speaks. Picking one sets the app's own language, the
/// same one Settings › Lectures › Language sets, which iOS applies at launch.
enum AppLanguage: String, CaseIterable {
    case en, ru, uk

    /// Its name in itself, so it reads the same whichever language is on.
    var name: String {
        switch self {
        case .en: return "English"
        case .ru: return "Русский"
        case .uk: return "Українська"
        }
    }

    /// The one the app runs in now.
    static var current: AppLanguage { LanguageStore.current }

    /// The one iOS launched the app in: the saved choice, else the phone's.
    static var launched: AppLanguage {
        let preferred = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? []
        return Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferred)
            .first.flatMap(AppLanguage.init) ?? .en
    }

    /// The language's own strings.
    var bundle: Bundle? {
        Bundle.main.path(forResource: rawValue, ofType: "lproj").flatMap(Bundle.init(path:))
    }

    /// Dates and numbers in this language, in the phone's region.
    var locale: Locale {
        Locale(languageCode: Locale.LanguageCode(rawValue), languageRegion: Locale.current.region)
    }
}
