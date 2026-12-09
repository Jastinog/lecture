import SwiftUI

// The action sheet: the screen dims, and a panel slides up from the bottom
// edge — the raised ground under a gold hairline — with its choices as rows,
// destructive ones in red, and "Cancel" set apart below them.

/// One button of an action sheet.
struct SheetAction {
    enum Role { case normal, destructive }

    let title: String
    var role = Role.normal
    let action: () -> Void

    static func destructive(_ title: String, action: @escaping () -> Void) -> SheetAction {
        SheetAction(title: title, role: .destructive, action: action)
    }
}

/// The app's one action sheet at a time, shown by `ActionSheetHost` at the root.
@MainActor
final class ActionSheets: ObservableObject {
    static let shared = ActionSheets()

    struct Sheet: Identifiable {
        let id = UUID()
        let title: String?
        let actions: [SheetAction]
    }

    @Published private(set) var current: Sheet?

    /// Slides a sheet up; "Cancel" is added at the bottom.
    func show(_ title: String? = nil, _ actions: [SheetAction]) {
        withAnimation(.easeOut(duration: 0.3)) { current = Sheet(title: title, actions: actions) }
    }

    func dismiss() {
        withAnimation(.easeIn(duration: 0.25)) { current = nil }
    }
}

/// Hosts the action sheet over the whole window. Attach once, at the root.
struct ActionSheetHost: View {
    @ObservedObject private var sheets = ActionSheets.shared

    var body: some View {
        ZStack(alignment: .bottom) {
            if let sheet = sheets.current {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { sheets.dismiss() }
                    .transition(.opacity)
                SheetPanel(sheet: sheet) { action in
                    sheets.dismiss()
                    action?()
                }
                .transition(.move(edge: .bottom))
                .id(sheet.id)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { sheets.dismiss() }
            }
        }
    }
}

private struct SheetPanel: View {
    let sheet: ActionSheets.Sheet
    /// Called with the chosen action, or nil for "Cancel".
    let finish: (((() -> Void))?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let title = sheet.title {
                Text(title)
                    .font(.app(.footnote))
                    .foregroundStyle(Palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .bottom) { Palette.separator.frame(height: 1) }
            }
            ForEach(sheet.actions.indices, id: \.self) { i in
                let action = sheet.actions[i]
                Button(action.title) { finish(action.action) }
                    .buttonStyle(SheetButtonStyle(kind: action.role == .destructive ? .destructive : .normal))
                    .overlay(alignment: .bottom) {
                        if i < sheet.actions.count - 1 { Palette.separator.frame(height: 1) }
                    }
            }
            Button("Cancel") { finish(nil) }
                .buttonStyle(SheetButtonStyle(kind: .cancel))
                .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.goldLine, lineWidth: 1) }
                .padding(.horizontal, 20)
                .padding(.top, 12)
        }
        .padding(.top, 4)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background {
            Palette.panel
                .overlay(alignment: .top) { Palette.goldLine.frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// The sheet's choices: plain rows in the text colour, red for a destructive
/// one; "Cancel" in gold.
private struct SheetButtonStyle: ButtonStyle {
    enum Kind { case normal, destructive, cancel }
    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        let color: Color = switch kind {
        case .normal: Palette.text
        case .destructive: Palette.rgb(0xB3382C, dark: 0xE5735F)
        case .cancel: Palette.accent
        }
        return configuration.label
            .font(.helvetica(17, weight: kind == .cancel ? .semibold : .regular))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background { if configuration.isPressed { Palette.accent.opacity(0.1) } }
            .contentShape(Rectangle())
    }
}

/// A destructive action confirmed with an action sheet:
/// tapping shows `message` over a red `confirm` choice and "Cancel".
struct ConfirmingButton<Label: View>: View {
    var message: String?
    let confirm: String
    let action: () -> Void
    @ViewBuilder var label: () -> Label

    init(_ message: String? = nil, confirm: String, action: @escaping () -> Void,
         @ViewBuilder label: @escaping () -> Label) {
        self.message = message
        self.confirm = confirm
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(role: .destructive) {
            ActionSheets.shared.show(message, [.destructive(confirm, action: action)])
        } label: {
            label()
        }
    }
}
