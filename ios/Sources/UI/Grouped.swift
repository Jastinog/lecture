import SwiftUI

// Grouped screens (settings, pickers): sections of rows on rounded dark panels,
// drawn here rather than borrowed from `List` so free content (a hero, a big
// button) can sit between panels on the same edges.

enum GroupedMetrics {
    /// Panel to screen edge.
    static let margin: CGFloat = 16
    static let corner: CGFloat = 18
    /// Row content to panel edge.
    static let rowInset: CGFloat = 16
    static let rowHeight: CGFloat = 50
}

extension Palette {
    /// The grouped panel's border and the hairlines between its rows.
    static let groupedBorder = separator
}

/// A scrolling grouped screen on the pinstripe. Holds `GroupedSection`s and any
/// free content between them (a hero, a big button), which lines up with the
/// panels' edges.
struct GroupedList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            // Grouped rows' type and controls, set once for the whole screen.
            .font(.groupedLabel)
            .toggleStyle(ClassicToggleStyle())
            .tint(Palette.accent)
            .padding(.horizontal, GroupedMetrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(PinstripeBackground())
    }
}

/// One section of a `GroupedList`: an optional embossed title, the panel of
/// rows, an optional centred footnote. Each child view of `content` is a row.
struct GroupedSection<Content: View>: View {
    var header: String?
    var footer: String?
    @ViewBuilder var content: Content

    init(_ header: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.header = header
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header {
                // Titles and footnotes stand on the rows' text edge.
                GroupHeader(header)
                    .padding(.horizontal, GroupedMetrics.rowInset)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
            }
            panel
            if let footer {
                GroupFooter(footer)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, GroupedMetrics.rowInset)
                    .padding(.top, 8)
            }
        }
        .padding(.bottom, 18)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    GroupedCell { row }
                    if row.id != rows.last?.id {
                        Rectangle().fill(Palette.groupedBorder).frame(height: 0.5)
                            .padding(.leading, GroupedMetrics.rowInset)
                    }
                }
            }
        }
        .groupedPanel()
    }
}

extension View {
    /// A grouped section's panel around this content: the raised ground,
    /// rounded.
    func groupedPanel() -> some View {
        background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: GroupedMetrics.corner, style: .continuous))
    }
}

/// A row of a grouped panel: inset content, the 44pt minimum, and the selection
/// blue behind it when the row reports itself selected.
private struct GroupedCell<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, GroupedMetrics.rowInset)
            .frame(maxWidth: .infinity, minHeight: GroupedMetrics.rowHeight, alignment: .leading)
            .backgroundPreferenceValue(RowSelectedKey.self) { on in
                if on { Palette.surfaceHigh }
            }
    }
}

/// Whether the row inside is selected (pressed, or held through a push):
/// `RowLink` and `RowButton` report it, outside a `List` too.
struct RowSelectedKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// A destructive action as a grouped row, centred ("Clear History"). It
/// confirms with an action sheet.
struct GroupedActionRow: View {
    let title: String
    var message: String?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        RowButton(action: {
            ActionSheets.shared.show(message, [.destructive(title, action: action)])
        }) {
            Text(title)
                .font(.groupedLabel)
                .rowForeground(isEnabled ? Palette.text : Palette.secondaryText)
                .frame(maxWidth: .infinity)
        }
    }
}

/// The big destructive button below a section: red words on a rounded panel.
struct ClassicDeleteButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.body, weight: .semibold))
            .foregroundStyle(Palette.destructive)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(RoundedRectangle(cornerRadius: GroupedMetrics.corner, style: .continuous)
                .fill(Palette.surface))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}
