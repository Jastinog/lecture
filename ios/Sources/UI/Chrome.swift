import SwiftUI
import UIKit

// The app's chrome: flat storm-cloud bars with a gold hairline, plain gold bar
// buttons, the tab bar, the search field, section titles, progress bars and
// the slider. (Type names keep the "Classic" of the iOS 6 look they replaced.)

// MARK: - Navigation bar (UIKit appearance)

/// Installs the navigation bar app-wide: the flat bar ground, a gold hairline
/// under it and the title in the serif face. Call once at launch, before the
/// first bar is created.
enum ClassicAppearance {
    static func apply() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Palette.navBarTint)
        appearance.shadowColor = UIColor(Palette.goldLine)
        appearance.titleTextAttributes = titleAttributes(size: 17)

        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.compactAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactScrollEdgeAppearance = appearance
        bar.prefersLargeTitles = false
        bar.tintColor = UIColor(Palette.accent)
    }

    private static func titleAttributes(size: CGFloat) -> [NSAttributedString.Key: Any] {
        [.foregroundColor: UIColor(Palette.text),
         .font: UIFont.serif(size)]
    }
}

// MARK: - Back button

extension View {
    /// Replaces the system back chevron with the iOS 6 arrow-shaped bordered
    /// button named after the previous screen. Apply to every pushed screen.
    func classicBackButton() -> some View {
        modifier(ClassicBackButton())
    }
}

private struct ClassicBackButton: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @State private var title = String(localized: "Back")

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ClassicToolbarItem(.leading) {
                    BackBarButton(title: title) { dismiss() }
                }
            }
            .background(PreviousTitleReader { title = $0.isEmpty ? String(localized: "Back") : $0 })
    }
}

/// The arrow-shaped back button, titled after the screen it returns to. Blue in
/// navigation bars, black in the player's bar.
struct BackBarButton: View {
    let title: String
    var black = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).frame(maxWidth: 110)
        }
        .buttonStyle(ClassicBackButtonStyle(black: black))
        .accessibilityLabel("Back to \(title)")
    }
}

/// The back button: a gold chevron and the previous screen's name, no bezel.
private struct ClassicBackButtonStyle: ButtonStyle {
    var black = false

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "chevron.left").font(.system(size: 17, weight: .medium))
            configuration.label
                .font(.helvetica(15, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundStyle(black ? Palette.text : Palette.accent)
        .opacity(configuration.isPressed ? 0.5 : 1)
        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Reads the title of the screen beneath this one in the navigation stack, for
/// the back button's label.
struct PreviousTitleReader: UIViewControllerRepresentable {
    let onTitle: (String) -> Void

    func makeUIViewController(context: Context) -> Probe { Probe(onTitle: onTitle) }
    func updateUIViewController(_ probe: Probe, context: Context) {}

    final class Probe: UIViewController {
        let onTitle: (String) -> Void
        init(onTitle: @escaping (String) -> Void) {
            self.onTitle = onTitle
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { fatalError() }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            guard let nav = navigationController else { return }
            // The stack entry hosting this probe is one of its ancestors.
            var ancestor: UIViewController? = self
            while let vc = ancestor, !nav.viewControllers.contains(vc) { ancestor = vc.parent }
            guard let screen = ancestor, let i = nav.viewControllers.firstIndex(of: screen), i > 0
            else { return }
            onTitle(nav.viewControllers[i - 1].navigationItem.title ?? "")
        }
    }
}

// MARK: - Title

/// A bar title in the serif face, shrinking before it gives up and truncates.
struct ClassicTitle: View {
    let title: String
    init(_ title: String) { self.title = title }

    /// Room kept clear on each side for the bar buttons ("Back", "Now
    /// Playing"); the title stays centered between them.
    static let sideClearance: CGFloat = 100

    var body: some View {
        Text(title)
            .font(.serif(fixed: 17))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .truncationMode(.tail)
            // The principal item isn't held between the bar buttons, so a long
            // title would run over them; past the room it shrinks, then cuts
            // with "…", as UINavigationBar did.
            .frame(maxWidth: max(Self.barWidth - 2 * Self.sideClearance, 0))
            .accessibilityAddTraits(.isHeader)
    }

    /// The navigation bar spans the window's screen.
    @MainActor private static var barWidth: CGFloat {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen.bounds.width ?? 390
    }
}

extension View {
    /// A tab's own title, as Home sets its name: on the left, at the top of
    /// the type scale. Screens pushed onto a tab keep theirs centred, between
    /// "Back" and the bar's buttons.
    func rootNavigationTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(title)
                        .font(.serif(fixed: 20))
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
            }
    }

    /// `navigationTitle` for titles that may run long (books, people, genres):
    /// the bar shows a `ClassicTitle`, which shrinks to fit.
    func classicNavigationTitle(_ title: String) -> some View {
        navigationTitle(title)
            .toolbar { ToolbarItem(placement: .principal) { ClassicTitle(title) } }
    }
}

// MARK: - Bar edges

enum BarMetrics {
    /// iOS 6 kept bar buttons 5pt from the screen edge. The hand-drawn bars
    /// (player, shelf, search) pad by this; system bars get `ClassicToolbarItem`.
    static let edgeInset: CGFloat = 5
}

/// A navigation-bar item on iOS 6's grid: placed on `edge` and moved out from
/// the modern bar's 16pt margin to `BarMetrics.edgeInset`. Use it for every bar item.
struct ClassicToolbarItem<Content: View>: ToolbarContent {
    let edge: HorizontalEdge
    @ViewBuilder var content: Content

    init(_ edge: HorizontalEdge, @ViewBuilder content: () -> Content) {
        self.edge = edge
        self.content = content()
    }

    var body: some ToolbarContent {
        let shift = 16 - BarMetrics.edgeInset
        ToolbarItem(placement: edge == .leading ? .topBarLeading : .topBarTrailing) {
            content.offset(x: edge == .leading ? -shift : shift)
        }
    }
}

// MARK: - Buttons

/// Which bar a bordered button sits on; each bar had its own bezel artwork.
enum BarButtonSkin {
    /// Blue-grey (navigation bars).
    case blue
    /// Bright blue "Done".
    case done
    /// Black (the player).
    case black
    /// Newsstand's translucent bezel over wood (the shelf).
    case wood

    fileprivate func image(pressed: Bool) -> String {
        switch self {
        case .blue: pressed ? "NavButtonPressed" : "NavButton"
        case .done: pressed ? "NavDonePressed" : "NavDone"
        case .black: pressed ? "BlackButtonPressed" : "BlackButton"
        case .wood: pressed ? "ShelfButtonPressed" : "ShelfButton"
        }
    }

    /// The bezel stretched to its frame: 5pt rounded caps either side.
    func bezel(pressed: Bool = false) -> Image {
        .classic(image(pressed: pressed), leading: 5, trailing: 5)
    }
}

/// A bordered bar button: the small glossy bezel iOS 6 put around every
/// navigation-bar item.
struct ClassicBarButtonStyle: ButtonStyle {
    var skin = BarButtonSkin.blue
    /// Off for full-colour artwork that carries its own emboss.
    var engraved = true

    func makeBody(configuration: Configuration) -> some View {
        BarBezel(skin: skin, pressed: configuration.isPressed, engraved: engraved) {
            configuration.label
        }
    }
}

/// A bar button: plain gold words or glyph, no bezel; "Done" in bold. Also
/// used by controls that aren't `Button`s.
struct BarBezel<Label: View>: View {
    var skin = BarButtonSkin.blue
    var pressed = false
    var engraved = true
    @ViewBuilder var label: Label
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.helvetica(15, weight: skin == .done ? .bold : .medium))
            .imageScale(.large)
            .foregroundStyle(skin == .black ? Palette.text : Palette.accent)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .frame(minWidth: 44, minHeight: 44)
            .opacity(isEnabled ? (pressed ? 0.5 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == ClassicBarButtonStyle {
    /// Blue-grey bordered bar button (navigation bars).
    static var classicBar: ClassicBarButtonStyle { ClassicBarButtonStyle() }
    /// Black bordered button (the player's bars).
    static var classicBlackBar: ClassicBarButtonStyle { ClassicBarButtonStyle(skin: .black) }
    /// Newsstand's bezel (the bookshelf header).
    static var classicWoodBar: ClassicBarButtonStyle { ClassicBarButtonStyle(skin: .wood) }
}

/// Large rounded glossy buttons: the blue call to action and the white secondary.
struct ClassicButtonStyle: ButtonStyle {
    enum Kind { case blue, white }
    var kind: Kind = .blue

    func makeBody(configuration: Configuration) -> some View {
        ClassicButtonBody(kind: kind, pressed: configuration.isPressed) { configuration.label }
    }
}

/// The big buttons: saffron for the main action, a gold-ruled outline for the
/// rest. Square-cornered (2pt).
private struct ClassicButtonBody<Label: View>: View {
    let kind: ClassicButtonStyle.Kind
    let pressed: Bool
    @ViewBuilder var label: Label
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.buttonsFillWidth) private var fills

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        label
            .frame(maxWidth: fills ? .infinity : nil)
            .foregroundStyle(kind == .blue ? Palette.onSaffron : Palette.text)
            .font(.helvetica(15, weight: .semibold))
            .minimumScaleFactor(fills ? 0.85 : 1)
            .padding(.horizontal, fills ? 8 : 16)
            .frame(minHeight: 44)
            .background {
                switch kind {
                case .blue: shape.fill(Palette.saffron)
                case .white: shape.strokeBorder(Palette.goldLine, lineWidth: 1)
                }
            }
            .opacity(isEnabled ? (pressed ? 0.7 : 1) : 0.5)
            .contentShape(shape)
    }
}

extension EnvironmentValues {
    /// Big buttons set side by side share the row equally (a page head's).
    @Entry var buttonsFillWidth = false
}

extension ButtonStyle where Self == ClassicButtonStyle {
    static var classicBlue: ClassicButtonStyle { ClassicButtonStyle(kind: .blue) }
    static var classicWhite: ClassicButtonStyle { ClassicButtonStyle(kind: .white) }
}

// MARK: - Section headers and footers

/// The title over a section of a plain list: small tracked capitals over a
/// gold hairline, on the list's ground (it sticks while the section scrolls).
struct PlainSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.label)
            .tracking(2)
            .foregroundStyle(Palette.secondaryText)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SectionBandInk.inset)
            .padding(.top, 22)
            .padding(.bottom, 9)
            .background(Palette.cell)
            .overlay(alignment: .bottom) {
                Palette.goldLine.frame(height: 1).padding(.horizontal, SectionBandInk.inset)
            }
            .listRowInsets(EdgeInsets())
            .textCase(nil)
    }
}

/// The section title's margins.
private enum SectionBandInk {
    static let inset: CGFloat = RowMetrics.margin
}

/// A word at the right end of a section title ("Clear", "Filter"). Overlay it
/// on a `PlainSectionHeader`.
struct SectionHeaderButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .font(.helvetica(12, weight: .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(Palette.accent)
            .padding(.trailing, SectionBandInk.inset)
            .padding(.top, 13)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

/// A grouped-table section title: small tracked capitals.
struct GroupHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title.uppercased())
            .font(.label)
            .tracking(2)
            .foregroundStyle(Palette.secondaryText)
            .textCase(nil)
    }
}

/// A grouped-table footnote, on the same left edge as the section titles.
struct GroupFooter: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.app(.footnote))
            .foregroundStyle(Palette.secondaryText)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A settings row: the title on the left, the value in grey on the right.
struct ValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title).font(.groupedLabel).rowForeground(Palette.text)
            Spacer(minLength: 8)
            Text(value).font(.groupedValue).rowForeground(Palette.secondaryText).lineLimit(1)
        }
    }
}

// MARK: - Tab bar

/// The tab bar: the bars' flat ground under a gold hairline, thin glyphs and
/// small labels, the selected tab in gold. Tapping the selected tab again pops
/// it to its root.
struct ClassicTabBar: View {
    @Binding var selection: SidebarTab
    var reselect: (SidebarTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SidebarTab.allCases) { tab in
                Button {
                    if selection == tab { reselect(tab) } else { selection = tab }
                } label: {
                    TabItem(tab: tab, selected: selection == tab)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .frame(height: 52)
        .background { Palette.navBarTint.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Palette.goldLine.frame(height: 1) }
    }

    private struct TabItem: View {
        let tab: SidebarTab
        let selected: Bool

        var body: some View {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 21, weight: .light))
                    .frame(height: 24)
                Text(tab.title)
                    .font(.helvetica(10, weight: .semibold))
                    .tracking(0.3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Palette.accent : Palette.secondaryText)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
    }
}

/// What a tab bar item shows: a UIKit template image, or a drawn glyph where
/// iOS 6 had no system item to borrow.
enum TabIcon {
    case classic(String)
    case gear
    case home
    case lecturer
}

/// A house for the Home tab: a pitched roof with its chimney over the walls,
/// the door cut out.
struct TabHouse: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y) }
        var p = Path()
        // Roof, eaves overhanging the walls.
        p.move(to: pt(0.5, 0.02))
        p.addLine(to: pt(1.0, 0.48))
        p.addLine(to: pt(0.9, 0.48))
        p.addLine(to: pt(0.9, 1.0))
        p.addLine(to: pt(0.1, 1.0))
        p.addLine(to: pt(0.1, 0.48))
        p.addLine(to: pt(0.0, 0.48))
        p.closeSubpath()
        // Chimney, standing on the roof's slope (not overlapping it, which
        // the even-odd fill would cut out).
        p.move(to: pt(0.7, 0.08))
        p.addLine(to: pt(0.83, 0.08))
        p.addLine(to: pt(0.83, 0.325))
        p.addLine(to: pt(0.7, 0.205))
        p.closeSubpath()
        // Door.
        p.addRoundedRect(in: CGRect(origin: pt(0.4, 0.62), size: CGSize(width: r.width * 0.2, height: r.height * 0.38)),
                         cornerSize: CGSize(width: 1.5, height: 1.5))
        return p
    }
}

/// A lecturer for the Lecturers tab, after Music's Artists glyph: a figure in
/// profile, speaking into a microphone on its stand.
struct TabLecturer: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y) }
        let w = r.width, h = r.height
        var p = Path()
        // Head, a little forward of the shoulders, on a neck.
        p.addEllipse(in: CGRect(origin: pt(0.5, 0.06), size: CGSize(width: w * 0.3, height: h * 0.36)))
        p.addRect(CGRect(origin: pt(0.6, 0.36), size: CGSize(width: w * 0.14, height: h * 0.12)))
        // Shoulders and chest.
        p.move(to: pt(0.38, 1.0))
        p.addCurve(to: pt(0.64, 0.44), control1: pt(0.38, 0.68), control2: pt(0.48, 0.44))
        p.addCurve(to: pt(1.0, 1.0), control1: pt(0.88, 0.44), control2: pt(1.0, 0.66))
        p.closeSubpath()
        // Microphone at the mouth: a rounded head tilted up toward it…
        let mic = Path(roundedRect: CGRect(x: -w * 0.1, y: -h * 0.055, width: w * 0.2, height: h * 0.11),
                       cornerRadius: h * 0.055)
        p.addPath(mic.applying(CGAffineTransform(rotationAngle: -.pi / 5)
            .concatenating(CGAffineTransform(translationX: r.minX + w * 0.4, y: r.minY + h * 0.34))))
        // …its arm slanting down to the stand, the stand and its foot.
        var arm = Path()
        arm.move(to: pt(0.34, 0.39))
        arm.addLine(to: pt(0.37, 0.42))
        arm.addLine(to: pt(0.24, 0.56))
        arm.addLine(to: pt(0.21, 0.53))
        arm.closeSubpath()
        p.addPath(arm)
        p.addRect(CGRect(origin: pt(0.2, 0.53), size: CGSize(width: w * 0.05, height: h * 0.42)))
        p.addRoundedRect(in: CGRect(origin: pt(0.08, 0.93), size: CGSize(width: w * 0.29, height: h * 0.07)),
                         cornerSize: CGSize(width: 1, height: 1))
        return p
    }
}

/// A gear for the Settings tab, solid with a round hole, in the weight of
/// UIKit's tab templates (there is no system Settings item to borrow).
struct TabGear: Shape {
    var teeth = 8

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let outer = r, inner = r * 0.74, hole = r * 0.3
        let step = 2 * Double.pi / Double(teeth)
        func point(_ radius: CGFloat, _ angle: Double) -> CGPoint {
            CGPoint(x: c.x + radius * CGFloat(cos(angle)), y: c.y + radius * CGFloat(sin(angle)))
        }
        var p = Path()
        for i in 0..<teeth {
            let a = Double(i) * step - .pi / 2
            if i == 0 { p.move(to: point(inner, a - step * 0.3)) }
            p.addLine(to: point(outer, a - step * 0.2))
            p.addLine(to: point(outer, a + step * 0.2))
            p.addLine(to: point(inner, a + step * 0.3))
            p.addArc(center: c, radius: inner, startAngle: .radians(a + step * 0.3),
                     endAngle: .radians(a + step * 0.7), clockwise: false)
        }
        p.closeSubpath()
        p.addEllipse(in: CGRect(x: c.x - hole, y: c.y - hole, width: hole * 2, height: hole * 2))
        return p
    }
}

// MARK: - Search bar

/// The blue-grey search bar: a white pill field in a gradient strip. While the
/// field is active, "Cancel" slides in beside it (clears and puts it away).
struct ClassicSearchBar<Scope: View>: View {
    @Binding var text: String
    let prompt: String
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool
    var autofocus = false
    /// When set, the bar stands in for the navigation bar: "Cancel" is always
    /// there, and leaves the screen.
    var onCancel: (() -> Void)? = nil
    /// UISearchBar's scope bar, under the field.
    var scope: Scope

    init(text: Binding<String>, prompt: String, onSubmit: @escaping () -> Void = {},
         autofocus: Bool = false, onCancel: (() -> Void)? = nil, @ViewBuilder scope: () -> Scope) {
        _text = text
        self.prompt = prompt
        self.onSubmit = onSubmit
        self.autofocus = autofocus
        self.onCancel = onCancel
        self.scope = scope()
    }

    var body: some View {
        SearchStrip {
            HStack(spacing: 6) {
                magnifier
                TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Palette.secondaryText))
                    .font(.helvetica(16))
                    .foregroundStyle(Palette.text)
                    .tint(Palette.accent)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit(onSubmit)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.secondaryText.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear")
                }
            }
        } accessory: {
            if onCancel != nil || focused {
                Button("Cancel") {
                    focused = false
                    if let onCancel { onCancel() } else { text = "" }
                }
                .buttonStyle(.classicBar)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        } scope: {
            scope
        }
        .animation(.easeInOut(duration: 0.25), value: focused)
        // Standing in for the navigation bar, it carries the bar's ground up
        // under the status bar.
        .background(alignment: .top) {
            if onCancel != nil {
                Palette.navBarTint.ignoresSafeArea(edges: .top).frame(height: 0)
            }
        }
        .onAppear { if autofocus { focused = true } }
    }

    private var magnifier: some View {
        Image(systemName: "magnifyingglass")
            .font(.system(size: 15, weight: .regular))
            .foregroundStyle(Palette.secondaryText)
    }
}

extension ClassicSearchBar where Scope == EmptyView {
    init(text: Binding<String>, prompt: String, onSubmit: @escaping () -> Void = {},
         autofocus: Bool = false, onCancel: (() -> Void)? = nil) {
        self.init(text: text, prompt: prompt, onSubmit: onSubmit, autofocus: autofocus,
                  onCancel: onCancel) { EmptyView() }
    }
}

/// A search bar that isn't a field: tapping it opens the search screen. An
/// optional bar button sits after the field, and an optional scope bar
/// (segmented controls) rides on the same strip beneath it.
struct SearchBarLink<Accessory: View, Scope: View>: View {
    let prompt: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var scope: Scope
    @EnvironmentObject private var router: NavRouter

    init(prompt: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() },
         @ViewBuilder scope: () -> Scope) {
        self.prompt = prompt
        self.accessory = accessory()
        self.scope = scope()
    }

    var body: some View {
        SearchStrip {
            // A button, not a link: in a list a link would grow a chevron.
            Button { router.push(SearchRoute()) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 15))
                    Text(prompt).font(.helvetica(16)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Palette.secondaryText)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search")
        } accessory: {
            accessory
        } scope: {
            scope
        }
    }
}

/// Whether a row with these `fields` matches what's typed in a list's search
/// bar: any field containing it, ignoring case (every row, while it's blank).
func searchMatches(_ query: String, _ fields: String?...) -> Bool {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return q.isEmpty || fields.contains { $0?.localizedCaseInsensitiveContains(q) == true }
}

/// A search bar heading a list, as iOS 6 Music and Contacts filtered theirs:
/// the first row, full width, scrolling away with the rows.
struct TableSearchBar: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        ClassicSearchBar(text: $text, prompt: prompt)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// The search strip and its field — square, ruled in gold — shared by both
/// search bars, with room for a bar button after the field.
private struct SearchStrip<Content: View, Accessory: View, Scope: View>: View {
    @ViewBuilder var content: Content
    @ViewBuilder var accessory: Accessory
    /// UISearchBar's scope bar: rows under the field on one stretched strip.
    @ViewBuilder var scope: Scope

    init(@ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory = { EmptyView() },
         @ViewBuilder scope: () -> Scope = { EmptyView() }) {
        self.content = content()
        self.accessory = accessory()
        self.scope = scope()
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                content
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background {
                        RoundedRectangle(cornerRadius: 2).fill(Palette.panel)
                            .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.goldLine, lineWidth: 1) }
                    }
                accessory
            }
            scope
        }
        .padding(.horizontal, RowMetrics.margin)
        .padding(.vertical, 8)
        .background(Palette.cell)
    }
}

// MARK: - Progress and sliders

/// A progress line: a faint track with the gold fill, 2pt thick, centred in
/// its frame.
struct ClassicProgressBar: View {
    let value: Double
    var height: CGFloat = 9

    var body: some View {
        GeometryReader { geo in
            let fraction = min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Palette.separator
                Palette.accent.frame(width: geo.size.width * fraction)
            }
            .frame(height: 2)
            .frame(maxHeight: .infinity)
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(formatPercent(value))
    }
}

/// A slider: a thin track, the gold run behind a small gold knob. The
/// Now Playing scrubber draws the same, a touch heavier.
struct ChromeSlider: View {
    enum Style { case standard, nowPlaying }

    let value: Double
    var range: ClosedRange<Double> = 0...1
    var style = Style.standard
    /// Called continuously while dragging with the new value.
    var onChange: (Double) -> Void
    /// `true` when a drag starts, `false` when it ends.
    var onEditingChanged: (Bool) -> Void = { _ in }

    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let knob: CGFloat = style == .nowPlaying ? 12 : 14
            let span = range.upperBound - range.lowerBound
            let fraction = span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
            let usable = geo.size.width - knob
            let x: CGFloat = knob / 2 + usable * fraction
            ZStack(alignment: .leading) {
                Palette.separator.frame(height: 2)
                Palette.accent.frame(width: x, height: 2)
                Circle().fill(Palette.accent)
                    .frame(width: knob, height: knob)
                    .scaleEffect(dragging ? 1.35 : 1)
                    .offset(x: x - knob / 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if !dragging { withAnimation(.easeOut(duration: 0.15)) { dragging = true }; onEditingChanged(true) }
                        let f = min(max((g.location.x - knob / 2) / max(usable, 1), 0), 1)
                        onChange(range.lowerBound + span * f)
                    }
                    .onEnded { _ in
                        withAnimation(.easeOut(duration: 0.15)) { dragging = false }
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: 30)
    }
}

// MARK: - Segmented control

/// A segmented control: square segments ruled in a hairline, the selected
/// one tinted gold.
struct ClassicSegmentedControl<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    var skin = BarButtonSkin.wood

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                let on = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .font(.helvetica(12, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? Palette.text : Palette.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background { if on { Palette.accent.opacity(0.14) } }
                        .overlay(alignment: .leading) {
                            if i > 0 { Palette.goldLine.frame(width: 1) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(height: 34)
        .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.goldLine, lineWidth: 1) }
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

/// "Edit" / "Done" in a bordered bar button, toggling the list's edit mode.
struct ClassicEditButton: View {
    @Environment(\.editMode) private var editMode

    var body: some View {
        let editing = editMode?.wrappedValue.isEditing == true
        Button(editing ? "Done" : "Edit") {
            withAnimation { editMode?.wrappedValue = editing ? .inactive : .active }
        }
        .buttonStyle(ClassicBarButtonStyle(skin: editing ? .done : .blue))
    }
}

// MARK: - Now Playing button

/// "Now Playing": a gold sound-wave glyph in the bar while a lecture is
/// loaded; it pushes the player onto the current stack.
struct NowPlayingBarButton: View {
    /// Kept for callers on the shelf.
    var onWood = false
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        if player.topic != nil {
            NavigationLink(value: NowPlayingRoute()) {
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(Palette.accent)
                    .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Now Playing")
        }
    }
}

/// The trailing bar slot for `NowPlayingBarButton`.
struct NowPlayingToolbarItem: ToolbarContent {
    var body: some ToolbarContent {
        ClassicToolbarItem(.trailing) { NowPlayingBarButton() }
    }
}

// MARK: - Activity indicator

/// The activity indicator, in grey (white on dark artwork), large when asked.
struct ClassicSpinner: View {
    enum Style { case gray, white, whiteLarge }

    var style = Style.gray

    var body: some View {
        ProgressView()
            .controlSize(style == .whiteLarge ? .large : .regular)
            .tint(style == .gray ? Palette.secondaryText : .white)
            .accessibilityLabel("Loading")
    }
}

// MARK: - Switch

/// A switch row: the label, then the system switch in gold.
struct ClassicToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 8)
            ClassicSwitch(isOn: configuration.$isOn)
        }
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

struct ClassicSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .tint(Palette.accent)
    }
}

// MARK: - Empty states

/// An empty or failed screen: no glyph, a title in the serif face and a line
/// of explanation in grey, centred where the rows would be.
struct ClassicEmptyState<Actions: View>: View {
    let title: String
    var message: String?
    var onPinstripe = false
    /// Overrides the ink, for other backgrounds (the shelf's maple).
    var color: Color?
    @ViewBuilder var actions: Actions

    init(_ title: String, message: String? = nil, onPinstripe: Bool = false, color: Color? = nil,
         @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title
        self.message = message
        self.onPinstripe = onPinstripe
        self.color = color
        self.actions = actions()
    }

    var body: some View {
        let color = color ?? Palette.secondaryText
        VStack(spacing: 8) {
            Text(title)
                .font(.serif(22))
                .foregroundStyle(self.color ?? Palette.text)
            if let message {
                Text(message)
                    .font(.app(.subheadline))
                    .foregroundStyle(color)
            }
            actions
                .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ClassicEmptyState where Actions == EmptyView {
    /// A search or filter that matched nothing.
    static var noResults: Self {
        Self(String(localized: "No Results"), message: String(localized: "Try a different search"))
    }
}

/// A page that couldn't load, with a button to try again.
struct LoadFailedState: View {
    let retry: () async -> Void

    var body: some View {
        ClassicEmptyState(String(localized: "Couldn’t Load"), message: String(localized: "Check your connection")) {
            Button("Try Again") { Task { await retry() } }.buttonStyle(.classicWhite)
        }
    }
}

// MARK: - Table rows

private struct RowHighlightedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True while the enclosing table row is selected (blue): its text turns white.
    var rowHighlighted: Bool {
        get { self[RowHighlightedKey.self] }
        set { self[RowHighlightedKey.self] = newValue }
    }
}

/// A row's stripe in a list ruled as Music's: its place, for the alternating
/// greys, and whether a numbered column is ruled off.
struct RowStripe: Equatable {
    let index: Int
    var numbered = false
}

private struct RowStripeKey: EnvironmentKey {
    static let defaultValue: RowStripe? = nil
}

extension EnvironmentValues {
    /// The row's stripe (see `zebraRow`, `trackRow`), nil outside a list.
    var rowStripe: RowStripe? {
        get { self[RowStripeKey.self] }
        set { self[RowStripeKey.self] = newValue }
    }
}

extension View {
    /// A list row ruled as Music's lists: greys alternating row by row, a light
    /// line along each row's top and a dark one along its bottom, whatever the
    /// theme. `index` is the row's place in its section. `RowLink`, `RowButton`
    /// and `nestedRowBackground` rows paint it themselves; any other row paints
    /// it with `zebraBackground`.
    func zebraRow(_ index: Int) -> some View {
        environment(\.rowStripe, RowStripe(index: index))
            .listRowSeparator(.hidden)
    }

    /// A row of a track list: a zebra row with a line after the number column
    /// (`LectureNumber`), as Music listed an album's songs.
    func trackRow(_ index: Int) -> some View {
        environment(\.rowStripe, RowStripe(index: index, numbered: true))
            .listRowSeparator(.hidden)
    }

    /// The zebra ground for a row that isn't a button (a note, a spinner).
    func zebraBackground(_ index: Int) -> some View {
        listRowBackground(ZebraRowBackground(stripe: RowStripe(index: index)))
            .listRowSeparator(.hidden)
    }
}

extension RandomAccessCollection {
    /// The elements with their places, for `ForEach` over zebra rows.
    var indexed: [(offset: Int, element: Element)] { Array(enumerated()) }
}

/// A list row's ground: the screen's, with a hairline along the bottom inset
/// to the row's margins. (Lists were zebra-striped in the iOS 6 look; the
/// stripe and its place are still passed for callers.)
struct ZebraRowBackground: View {
    let stripe: RowStripe
    @Environment(\.displayScale) private var scale

    var body: some View {
        Palette.cell
            .overlay(alignment: .bottom) {
                Palette.separator.frame(height: 1 / scale).padding(.horizontal, RowMetrics.margin)
            }
    }
}

/// A UITableViewCell's selection in SwiftUI: while the row is pressed or
/// `selected`, its text turns white (see `rowForeground`) and a disclosure arrow,
/// if any, turns white too. The blue itself is the row's background, set by
/// `RowLink` / `RowButton`, which learn about presses through `pressed`.
struct ClassicRowStyle: ButtonStyle {
    var selected = false
    var disclosure = false
    var pressed: Binding<Bool>? = nil

    func makeBody(configuration: Configuration) -> some View {
        let on = selected || configuration.isPressed
        HStack(spacing: 8) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
            if disclosure {
                RowDisclosure(on: on)
            }
        }
        .foregroundStyle(Palette.text)
        .environment(\.rowHighlighted, on)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onChange(of: configuration.isPressed) { _, isPressed in pressed?.wrappedValue = isPressed }
    }
}

/// The disclosure arrow, white on a selected row. It fades out while the row's
/// swipe button or edit control is out.
private struct RowDisclosure: View {
    let on: Bool
    @Environment(\.rowAccessoryHidden) private var hidden

    var body: some View {
        if !hidden {
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.secondaryText.opacity(0.7))
                .transition(.opacity)
        }
    }
}

/// UIKit's blue selection gradient as a row background, else the plain cell
/// or, in a zebra list, the ruled grey.
private func rowBackground(_ on: Bool, track: RowStripe?) -> some View {
    Group {
        if on {
            Palette.cell.overlay(Palette.accent.opacity(0.12))
        } else if let track {
            ZebraRowBackground(stripe: track)
        } else {
            Palette.cell
        }
    }
}

extension View {
    /// The row background for a row whose `RowButton` shares a stack with other
    /// controls: a list reads the background only off the row itself, so it's
    /// set here, blue while the button is pressed.
    func nestedRowBackground() -> some View {
        modifier(NestedRowBackground())
    }
}

private struct NestedRowBackground: ViewModifier {
    @Environment(\.rowStripe) private var track
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(RowSelectedKey.self) { on = $0 }
            .listRowBackground(rowBackground(on, track: track))
    }
}

/// A table row that pushes `value`, iOS 6 style: it turns blue under the finger,
/// stays blue while the next screen slides in, and fades back when you return.
struct RowLink<Label: View>: View {
    private let open: (NavRouter) -> Void
    var disclosure = true
    private var longPress: (() -> Void)?
    @ViewBuilder var label: Label

    @EnvironmentObject private var router: NavRouter
    @State private var pressed = false
    @Environment(\.rowStripe) private var track
    /// Set when a long press fires, so letting go doesn't also open the row.
    @State private var longPressed = false
    /// Held after the push; cleared once the stack is back at `depth`.
    @State private var selected = false
    @State private var depth = 0

    init<Value: Hashable>(value: Value, disclosure: Bool = true, @ViewBuilder label: () -> Label) {
        self.open = { $0.push(value) }
        self.disclosure = disclosure
        self.label = label()
    }

    /// A row whose destination is chosen by `open` (which pushes onto the stack).
    init(disclosure: Bool = true, open: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.open = { _ in open() }
        self.disclosure = disclosure
        self.label = label()
    }

    /// A long press does `action` instead of opening the row (iOS 6 had no
    /// context menus; the row offers an action sheet).
    func onLongPress(_ action: @escaping () -> Void) -> Self {
        var copy = self
        copy.longPress = action
        return copy
    }

    var body: some View {
        Button {
            if longPressed { longPressed = false; return }
            depth = router.path.count
            selected = true
            open(router)
        } label: {
            label
        }
        .buttonStyle(ClassicRowStyle(selected: selected, disclosure: disclosure, pressed: $pressed))
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            longPressed = true
            longPress?()
        }, isEnabled: longPress != nil)
        .onChange(of: pressed) { _, isPressed in if isPressed { longPressed = false } }
        .listRowBackground(rowBackground(selected || pressed, track: track))
        .preference(key: RowSelectedKey.self, value: selected || pressed)
        .onChange(of: router.path.count) { _, count in
            if selected && count <= depth {
                withAnimation(.easeOut(duration: 0.3)) { selected = false }
            }
        }
    }
}

/// A table row that acts in place: blue while pressed.
struct RowButton<Label: View>: View {
    var disclosure = false
    let action: () -> Void
    @ViewBuilder var label: Label
    @State private var pressed = false
    @Environment(\.rowStripe) private var track

    init(disclosure: Bool = false, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.disclosure = disclosure
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) { label }
            .buttonStyle(ClassicRowStyle(disclosure: disclosure, pressed: $pressed))
            .listRowBackground(rowBackground(pressed, track: track))
            .preference(key: RowSelectedKey.self, value: pressed)
    }
}

extension View {
    /// Text colour that turns white in a selected row.
    func rowForeground(_ color: Color) -> some View {
        modifier(RowForeground(color: color))
    }
}

private struct RowForeground: ViewModifier {
    let color: Color
    @Environment(\.rowHighlighted) private var highlighted

    func body(content: Content) -> some View {
        content.foregroundStyle(color)
    }
}

extension Image {
    /// A glyph standing as a bar button: gold, 44pt square.
    func barGlyph() -> some View {
        font(.system(size: 18, weight: .light))
            .foregroundStyle(Palette.accent)
            .frame(width: 40, height: 44)
            .contentShape(Rectangle())
    }
}
