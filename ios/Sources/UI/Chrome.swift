import SwiftUI
import UIKit

// The app's chrome, after Saga: dark bars with warm off-white titles, amber
// pills for the main action, the tab bar, the search field, section headings,
// progress, sliders, segmented pills, empty states and list rows. (Some type
// names keep the "Classic" of the iOS 6 look they replaced.)

// MARK: - Navigation bar (UIKit appearance)

/// Dark bars with warm off-white titles, installed app-wide. At rest the bar is
/// clear, so a page's glow runs up under it; once content scrolls under it, it
/// turns into the stage colour, frosted. Call once at launch.
enum ClassicAppearance {
    static func apply() {
        let text = UIColor(Palette.text)
        func styled(_ appearance: UINavigationBarAppearance) -> UINavigationBarAppearance {
            appearance.titleTextAttributes = [.foregroundColor: text,
                                              .font: UIFont.systemFont(ofSize: 17, weight: .semibold)]
            appearance.largeTitleTextAttributes = [.foregroundColor: text,
                                                   .font: UIFont.systemFont(ofSize: 32, weight: .heavy)]
            return appearance
        }
        let clear = UINavigationBarAppearance()
        clear.configureWithTransparentBackground()
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithDefaultBackground()
        scrolled.backgroundEffect = UIBlurEffect(style: .systemChromeMaterialDark)
        scrolled.backgroundColor = UIColor(Palette.background).withAlphaComponent(0.82)
        scrolled.shadowColor = UIColor.white.withAlphaComponent(0.06)
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = styled(scrolled)
        bar.compactAppearance = styled(scrolled.copy())
        bar.scrollEdgeAppearance = styled(clear)
        bar.compactScrollEdgeAppearance = styled(clear.copy())
        bar.tintColor = text
    }
}

// MARK: - Back button

extension View {
    /// Pushed screens keep the system's back chevron, in the text colour.
    /// (Kept as a seam: it once drew the iOS 6 arrow button.)
    func classicBackButton() -> some View {
        self
    }
}

/// A back chevron for screens that draw their own bar (the player).
struct BackBarButton: View {
    let title: String
    var black = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.down")
        }
        .buttonStyle(CircleButtonStyle(size: 44))
        .accessibilityLabel("Back to \(title)")
    }
}

// MARK: - Title

/// A bar title, shrinking before it gives up and truncates.
struct ClassicTitle: View {
    let title: String
    init(_ title: String) { self.title = title }

    /// Room kept clear on each side for the bar buttons.
    static let sideClearance: CGFloat = 70

    var body: some View {
        Text(title)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .truncationMode(.tail)
            .frame(maxWidth: max(Self.barWidth - 2 * Self.sideClearance, 0))
            .accessibilityAddTraits(.isHeader)
    }

    @MainActor private static var barWidth: CGFloat {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen.bounds.width ?? 390
    }
}

extension View {
    /// A tab's own title: large and heavy over the list, folding into the bar
    /// as the list scrolls. Screens pushed onto a tab keep theirs inline.
    func rootNavigationTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
    }

    /// `navigationTitle` for titles that may run long (topics, lecturers):
    /// inline, shrinking to fit.
    func classicNavigationTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { ClassicTitle(title) } }
    }
}

// MARK: - Bar edges

enum BarMetrics {
    /// The hand-drawn bars (player, shelf, search) pad by this.
    static let edgeInset: CGFloat = 16
}

/// A navigation-bar item on `edge`. (Kept as a seam: it once moved items out
/// to iOS 6's 5pt margin.)
struct ClassicToolbarItem<Content: View>: ToolbarContent {
    let edge: HorizontalEdge
    @ViewBuilder var content: Content

    init(_ edge: HorizontalEdge, @ViewBuilder content: () -> Content) {
        self.edge = edge
        self.content = content()
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: edge == .leading ? .topBarLeading : .topBarTrailing) { content }
    }
}

// MARK: - Buttons

/// Which bar a bar button sits on. Only `done` still looks different (bold).
enum BarButtonSkin {
    case blue, done, black, wood
}

/// A bar button: plain words or a glyph in the text colour.
struct ClassicBarButtonStyle: ButtonStyle {
    var skin = BarButtonSkin.blue
    var engraved = true

    func makeBody(configuration: Configuration) -> some View {
        BarBezel(skin: skin, pressed: configuration.isPressed, engraved: engraved) {
            configuration.label
        }
    }
}

/// A bar button's look, also used by controls that aren't `Button`s.
struct BarBezel<Label: View>: View {
    var skin = BarButtonSkin.blue
    var pressed = false
    var engraved = true
    @ViewBuilder var label: Label
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.system(size: 17, weight: skin == .done ? .bold : .regular))
            .foregroundStyle(skin == .done ? Palette.accent : Palette.text)
            .lineLimit(1)
            .frame(minWidth: 44, minHeight: 44)
            .opacity(isEnabled ? (pressed ? 0.5 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == ClassicBarButtonStyle {
    static var classicBar: ClassicBarButtonStyle { ClassicBarButtonStyle() }
    static var classicBlackBar: ClassicBarButtonStyle { ClassicBarButtonStyle(skin: .black) }
    static var classicWoodBar: ClassicBarButtonStyle { ClassicBarButtonStyle(skin: .wood) }
}

/// The big buttons: `.primaryPill` is the one thing to do on a screen (amber,
/// dark label); `.secondaryPill` sits beside it.
struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary
    var height: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        PillBody(kind: kind, height: height, pressed: configuration.isPressed) { configuration.label }
    }
}

private struct PillBody<Label: View>: View {
    let kind: PillButtonStyle.Kind
    let height: CGFloat
    let pressed: Bool
    @ViewBuilder var label: Label
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.buttonsFillWidth) private var fills

    var body: some View {
        label
            .frame(maxWidth: fills ? .infinity : nil)
            .font(.app(.body, weight: .bold))
            .foregroundStyle(kind == .primary ? Palette.onAccent : Palette.text)
            .lineLimit(1)
            .minimumScaleFactor(fills ? 0.85 : 1)
            .padding(.horizontal, fills ? 12 : 20)
            .frame(minHeight: height)
            .background(Capsule().fill(kind == .primary ? Palette.accent : Color.white.opacity(0.1)))
            .opacity(isEnabled ? (pressed ? 0.75 : 1) : 0.4)
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: pressed)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var primaryPill: PillButtonStyle { PillButtonStyle(kind: .primary) }
    static var secondaryPill: PillButtonStyle { PillButtonStyle(kind: .secondary) }
}

/// The old names for the pills: `classicBlue` the amber one, `classicWhite`
/// the quiet one.
typealias ClassicButtonStyle = PillButtonStyle

extension ButtonStyle where Self == PillButtonStyle {
    static var classicBlue: PillButtonStyle { PillButtonStyle(kind: .primary, height: 44) }
    static var classicWhite: PillButtonStyle { PillButtonStyle(kind: .secondary, height: 44) }
}

extension EnvironmentValues {
    /// Big buttons set side by side share the row equally (a page head's).
    @Entry var buttonsFillWidth = false
}

/// A round icon button on a translucent disc (the topic page's shelf and
/// download, the player's tools).
struct CircleButtonStyle: ButtonStyle {
    var size: CGFloat = 50
    var fill: Color = .white.opacity(0.1)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(19, weight: .semibold))
            .foregroundStyle(Palette.text)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .contentShape(Circle())
    }
}

extension ButtonStyle where Self == CircleButtonStyle {
    static var circle: CircleButtonStyle { CircleButtonStyle() }
}

/// A borderless glyph that dips under the finger (transport keys).
struct PressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Section headers and footers

/// A section's heading in a plain list: bold, on the stage, staying put while
/// its rows scroll under it.
struct PlainSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.app(.title3, weight: .bold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, RowMetrics.margin)
            .padding(.top, 18)
            .padding(.bottom, 8)
            .background(Palette.background)
            .listRowInsets(EdgeInsets())
            .textCase(nil)
    }
}

typealias ListHeader = PlainSectionHeader

/// A word at the right end of a section title ("Clear", "All"). Overlay it
/// on a `PlainSectionHeader`.
struct SectionHeaderButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .font(.app(.subheadline, weight: .semibold))
            .foregroundStyle(Palette.accent)
            .buttonStyle(.plain)
            .padding(.trailing, RowMetrics.margin)
            .padding(.top, 10)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

/// A grouped section's title, small and quiet over its panel.
struct GroupHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title.uppercased())
            .font(.app(.footnote, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Palette.secondaryText)
            .textCase(nil)
    }
}

/// A grouped section's footnote.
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

/// A settings row: the title, then its value in grey on the right.
struct ValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title).font(.groupedLabel).foregroundStyle(Palette.text)
            Spacer(minLength: 8)
            Text(value).font(.groupedValue).foregroundStyle(Palette.secondaryText).lineLimit(1)
        }
    }
}

// MARK: - Tab bar

/// The tab bar: five glyphs on the stage, the selected one lit in warm white
/// and filled. Tapping the selected tab again pops it to its root.
struct ClassicTabBar: View {
    @Binding var selection: SidebarTab
    var reselect: (SidebarTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SidebarTab.allCases) { tab in
                let on = selection == tab
                Button {
                    if on { reselect(tab) } else { selection = tab }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .font(.ui(20, weight: on ? .semibold : .regular))
                            .symbolVariant(on ? .fill : .none)
                            .frame(height: 26)
                        Text(tab.title)
                            .font(.ui(10, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? Palette.text : Palette.secondaryText.opacity(0.8))
                    .frame(maxWidth: .infinity, minHeight: 49)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
        .frame(height: 52, alignment: .top)
        .background(Palette.background.ignoresSafeArea(edges: .bottom))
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
                    .font(.app(.body))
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
                .font(.app(.body, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .buttonStyle(.plain)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        } scope: {
            scope
        }
        .animation(.snappy(duration: 0.25), value: focused)
        // Standing in for the navigation bar, it carries the bar's ground up
        // under the status bar.
        .background(alignment: .top) {
            if onCancel != nil {
                Palette.background.ignoresSafeArea(edges: .top).frame(height: 0)
            }
        }
        .onAppear { if autofocus { focused = true } }
    }

    private var magnifier: some View {
        Image(systemName: "magnifyingglass")
            .font(.ui(16, weight: .semibold))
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
                    Image(systemName: "magnifyingglass").font(.ui(16, weight: .semibold))
                    Text(prompt).font(.app(.body)).lineLimit(1)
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
            HStack(spacing: 10) {
                content
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.surface))
                accessory
            }
            scope
        }
        .padding(.horizontal, RowMetrics.margin)
        .padding(.vertical, 6)
        .background(Palette.background)
    }
}

// MARK: - Progress and sliders

/// A thin progress line: a faint track with the amber fill, centred in its
/// frame.
struct ClassicProgressBar: View {
    let value: Double
    var height: CGFloat = 9
    var thickness: CGFloat = 4
    var fill: Color = Palette.accent

    var body: some View {
        GeometryReader { geo in
            let fraction = min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                if fraction > 0 {
                    Capsule().fill(fill).frame(width: max(thickness, geo.size.width * fraction))
                }
            }
            .frame(height: thickness)
            .frame(maxHeight: .infinity)
        }
        .frame(height: max(height, thickness))
        .accessibilityElement()
        .accessibilityValue(formatPercent(value))
    }
}

/// A slider drawn as a progress line that thickens under the finger; the
/// player's scrubber and the vinyl volume.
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
    /// What the current touch turned out to be. A slider inside a scroll view
    /// sees every vertical swipe too: those are left to the scroll, and only a
    /// sideways drag or a tap moves the value.
    @State private var touch: Touch = .undecided
    private enum Touch { case undecided, sliding, scrolling }

    var body: some View {
        GeometryReader { geo in
            let span = range.upperBound - range.lowerBound
            let valueAt = { (x: CGFloat) in range.lowerBound + span * min(max(x / max(geo.size.width, 1), 0), 1) }
            let fraction = span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
            let thickness: CGFloat = dragging ? 10 : 6
            let fill = style == .nowPlaying ? Palette.text : Palette.accent
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(fill).frame(width: max(thickness, geo.size.width * fraction))
            }
            .frame(height: thickness)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .animation(.snappy(duration: 0.2), value: dragging)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if touch == .undecided {
                            let w = abs(g.translation.width), h = abs(g.translation.height)
                            guard max(w, h) >= 4 else { return }
                            touch = w >= h ? .sliding : .scrolling
                            if touch == .sliding { dragging = true; onEditingChanged(true) }
                        }
                        if touch == .sliding { onChange(valueAt(g.location.x)) }
                    }
                    .onEnded { g in
                        switch touch {
                        case .undecided:   // a tap: jump there
                            onEditingChanged(true)
                            onChange(valueAt(g.location.x))
                            onEditingChanged(false)
                        case .sliding:
                            dragging = false
                            onEditingChanged(false)
                        case .scrolling:
                            break
                        }
                        touch = .undecided
                    }
            )
        }
        .frame(height: 30)
    }
}

// MARK: - Segmented control

/// A segmented control: pills on a dark track, the selected one raised.
struct ClassicSegmentedControl<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    var skin = BarButtonSkin.wood
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let on = option.value == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(.app(.subheadline, weight: on ? .bold : .semibold))
                        .foregroundStyle(on ? Palette.text : Palette.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(.white.opacity(0.14))
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.07)))
    }
}

/// "Edit" / "Done" as a bar button, toggling the list's edit mode.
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

// MARK: - Activity indicator

/// A spinner in grey (white on artwork), large when asked.
struct ClassicSpinner: View {
    enum Style { case gray, white, whiteLarge }

    var style = Style.gray
    var color: Color? = nil

    var body: some View {
        ProgressView()
            .controlSize(style == .whiteLarge ? .large : .regular)
            .tint(color ?? (style == .gray ? Palette.secondaryText : .white))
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

/// An empty or failed screen: a soft glyph, a title and a line of explanation,
/// centred where the rows would be, with room for a button.
struct ClassicEmptyState<Actions: View>: View {
    let title: String
    var message: String?
    var symbol: String?
    var onPinstripe = false
    /// Overrides the ink, for other backgrounds.
    var color: Color?
    @ViewBuilder var actions: Actions

    init(_ title: String, message: String? = nil, symbol: String? = nil, onPinstripe: Bool = false,
         color: Color? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title
        self.message = message
        self.symbol = symbol
        self.onPinstripe = onPinstripe
        self.color = color
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.ui(40, weight: .light))
                    .foregroundStyle(Palette.secondaryText)
                    .padding(.bottom, 6)
            }
            Text(title)
                .font(.app(.title3, weight: .bold))
                .foregroundStyle(color ?? Palette.text)
            if let message {
                Text(message)
                    .font(.app(.subheadline))
                    .foregroundStyle(color ?? Palette.secondaryText)
            }
            actions
                .padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ClassicEmptyState where Actions == EmptyView {
    /// A search or filter that matched nothing.
    static var noResults: Self {
        Self(String(localized: "No Results"), message: String(localized: "Try a different search"),
             symbol: "magnifyingglass")
    }
}

/// A page that couldn't load, with a button to try again.
struct LoadFailedState: View {
    let retry: () async -> Void

    var body: some View {
        ClassicEmptyState(String(localized: "Couldn’t Load"), message: String(localized: "Check your connection"),
                          symbol: "wifi.exclamationmark") {
            Button("Try Again") { Task { await retry() } }.buttonStyle(.secondaryPill)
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
        Palette.background
            .overlay(alignment: .bottom) {
                Palette.separator.frame(height: 1 / scale).padding(.leading, RowMetrics.margin)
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
            Palette.surfaceHigh
        } else if let track {
            ZebraRowBackground(stripe: track)
        } else {
            Palette.background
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
    /// A glyph standing as a bar button: in the text colour, 44pt square.
    func barGlyph() -> some View {
        font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.text)
            .frame(width: 40, height: 44)
            .contentShape(Rectangle())
    }
}
