import SwiftUI
import CoreGraphics

/// The palette: storm cloud, molten gold and saffron.
///
/// The dark theme is the cloud — Krishna's colour, ghana-shyama — with gold
/// lines and lettering, Radha's tapta-kanchana. The light theme is the same
/// gold and ink on warm paper. Saffron marks the one main action on a screen.
/// Colours that differ carry both variants and follow the trait.
enum Palette {
    /// Gold: links, values, the selected tab, progress, the playing lecture.
    /// Darker on paper so small text keeps 4.5:1.
    static let accent = rgb(0x8C6420, dark: 0xE2B45A)
    /// The same gold, for fills that mark a selection or progress.
    static let selection = accent
    /// Saffron: the main action (play, continue).
    static let saffron = rgb(0xD9651F, dark: 0xE8762B)
    /// Text and glyphs on saffron.
    static let onSaffron = rgb(0x1A1410)
    /// Gold hairlines: frames, the rule under a section title, bar edges.
    static let goldLine = shade(UIColor(red: 0.55, green: 0.39, blue: 0.13, alpha: 0.28),
                                dark: UIColor(red: 0.89, green: 0.71, blue: 0.35, alpha: 0.24))

    /// Row text.
    static let text = rgb(0x1E2536, dark: 0xF1E8D6)
    /// A row's second line (lecturers) and running text.
    static let detailText = rgb(0x3A4152, dark: 0xD9D2C3)
    static let bodyText = rgb(0x2A3142, dark: 0xCFC8B9)
    /// Secondary text and captions.
    static let secondaryText = rgb(0x5E6577, dark: 0xA3A9B8)
    /// The hairline between rows.
    static let separator = rgb(0xDDD3C0, dark: 0x2A3243)
    /// The ground of every screen and list.
    static let cell = rgb(0xF4EFE4, dark: 0x1A202D)
    /// Lists are no longer striped: both stripes are the ground.
    static let trackRow = cell
    static let trackRowAlternate = cell
    static let trackRule = separator
    static let trackRuleHighlight = Color.clear
    /// A raised panel (grouped sections, cards).
    static let panel = rgb(0xFBF8F1, dark: 0x222A3A)

    /// Section titles and footnotes: formerly embossed, now plain.
    static let embossed = secondaryText
    static let embossedStrong = text
    static let embossShadow = Color.clear

    /// The bars' ground, a shade off the screen's.
    static let navBarTint = rgb(0xF0EADD, dark: 0x171C27)

    /// The call to action: flat saffron.
    static let blueButton = Gloss(top: saffron, upperMid: saffron, lowerMid: saffron, bottom: saffron)
    /// Progress fill: flat gold.
    static let progress = Gloss(top: accent, upperMid: accent, lowerMid: accent, bottom: accent)

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }

    /// A colour with its own shade in the dark theme.
    static func rgb(_ light: UInt32, dark: UInt32) -> Color {
        shade(UIColor(rgb(light)), dark: UIColor(rgb(dark)))
    }

    /// Picks between two colours by the trait; both are built once, up front.
    static func shade(_ light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { $0.isDark ? dark : light })
    }
}

extension UITraitCollection {
    var isDark: Bool { userInterfaceStyle == .dark }
}

// MARK: - Theme

/// The look picked in Settings: light, dark, or whichever the phone uses.
enum AppTheme: String, CaseIterable {
    case light, dark, system

    var title: String {
        switch self {
        case .light:  return String(localized: "Light")
        case .dark:   return String(localized: "Dark")
        case .system: return String(localized: "Automatic")
        }
    }

    var style: UIUserInterfaceStyle {
        switch self {
        case .light:  return .light
        case .dark:   return .dark
        case .system: return .unspecified
        }
    }
}

/// Keeps the picked theme and imposes it on the app's windows, so UIKit's bars
/// and the SwiftUI views under them switch together.
@MainActor
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()
    private static let key = "vuhe.theme"

    @Published var theme: AppTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Self.key)
            apply()
        }
    }

    private init() {
        theme = UserDefaults.standard.string(forKey: Self.key).flatMap(AppTheme.init) ?? .dark
    }

    func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = theme.style }
        }
    }
}

/// A four-stop iOS 6 gloss: a lighter upper half and a darker lower half with a
/// hard edge in the middle, which is what gave every bar and button its shine.
struct Gloss {
    let top, upperMid, lowerMid, bottom: Color

    var gradient: LinearGradient {
        LinearGradient(stops: [.init(color: top, location: 0), .init(color: upperMid, location: 0.5),
                               .init(color: lowerMid, location: 0.5), .init(color: bottom, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Original artwork

extension Image {
    /// An original iOS 6.1 image from `Assets.xcassets/Classic` (UIKit, the Music
    /// player and Newsstand), at its natural size.
    static func classic(_ name: String) -> Image {
        Image("Classic/" + name)
    }

    /// An original iOS 6.1 image stretched the way UIKit stretched it: the caps
    /// keep their size and only the strip between them stretches.
    static func classic(_ name: String, top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0,
                        trailing: CGFloat = 0) -> Image {
        Image("Classic/" + name)
            .resizable(capInsets: EdgeInsets(top: top, leading: leading, bottom: bottom, trailing: trailing),
                       resizingMode: .stretch)
    }
}

/// Fills its frame with an image scaled up uniformly (never stretched), cropping
/// the overflow. For textures that would look wrong distorted: linen, wood.
struct AspectFillImage: View {
    let image: Image
    var alignment: Alignment = .center

    var body: some View {
        Color.clear
            .overlay(alignment: alignment) { image.resizable().scaledToFill() }
            .clipped()
            .allowsHitTesting(false)
    }
}

// MARK: - Backgrounds

/// The ground behind grouped lists and pages: the storm cloud, a little
/// lighter where it gathers at the top; plain paper in the light theme.
/// (The name stays from the pinstripe it replaced.)
struct PinstripeBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Palette.cell
            .overlay(alignment: .top) {
                if scheme == .dark {
                    RadialGradient(colors: [Palette.rgb(0x2B3449), Palette.rgb(0x2B3449).opacity(0)],
                                   center: .top, startRadius: 0, endRadius: 420)
                        .frame(height: 420)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}


// MARK: - Screen and row styling

extension View {
    /// The ground for plain lists (catalog, history, search…). Apply to the
    /// screen's root list. Sections sit flush against each other and the bar.
    /// (`emptyRowHeight` is kept for callers; the space under the last row
    /// stays blank.)
    func plainBackground(emptyRowHeight: CGFloat? = 44) -> some View {
        flushSections()
            .scrollContentBackground(.hidden)
            .background(Palette.cell.ignoresSafeArea())
    }

    @ViewBuilder
    private func flushSections() -> some View {
        listSectionSpacing(0)
            .contentMargins(.top, 0, for: .scrollContent)
    }

    /// Pinstripe backdrop for grouped lists (settings, pickers, the book page).
    func pinstripeBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(PinstripeBackground())
    }

    /// A plain-list row the iOS 6 way: the full width of the screen with 10pt
    /// margins of its own, and the light-grey hairline running edge to edge.
    /// (Rows are cell-coloured on their own; leaving the background alone lets a
    /// selected row turn blue.) Apply to the rows, their `ForEach` or `Section`.
    func plainRow() -> some View {
        padding(.horizontal, RowMetrics.margin)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .listRowInsets(EdgeInsets())
            .listRowSeparatorTint(Palette.separator)
            // The storm ground under rows that draw none of their own (a row's
            // own background, set closer to it, wins).
            .listRowBackground(Palette.cell)
    }

    /// Text pressed into the pinstripe: dark slate with a white highlight below
    /// (light grey with a dark edge below, on the dark theme's linen). Surfaces
    /// that stay light in both themes set `.colorScheme(.light)` on themselves.
    func embossed(_ color: Color = Palette.embossed) -> some View {
        foregroundStyle(color)
    }

    /// Text engraved into dark chrome: white with a black edge above.
    func engraved(_ color: Color = .white) -> some View {
        foregroundStyle(color)
    }

    /// A cover lifted off the page by a soft shadow below it, cast by a shape
    /// behind the cover rather than by its pixels, so a scrolling list doesn't
    /// render each cover's shadow offscreen. Covers are square-cornered.
    func coverShadow() -> some View {
        overlay { Rectangle().strokeBorder(Palette.goldLine, lineWidth: 1) }
    }

    /// The strict double frame round a large cover or portrait: a gold line
    /// `gap` out from the picture, a fainter one on its edge.
    func goldFrame(gap: CGFloat = 4) -> some View {
        overlay { Rectangle().strokeBorder(Palette.goldLine, lineWidth: 1) }
            .padding(gap)
            .overlay { Rectangle().strokeBorder(Palette.accent.opacity(0.55), lineWidth: 1) }
    }
}
