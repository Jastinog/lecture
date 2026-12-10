import SwiftUI

// The calendar's banner: the month or day between two gold arrows.

// MARK: - Banner

/// The strip under the bar that names the day or month, with gold arrows
/// either side.
struct CalendarBanner<Title: View>: View {
    var canStepForward = true
    let step: (Int) -> Void
    @ViewBuilder var title: Title

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", label: String(localized: "Previous")) { step(-1) }
            title
                .frame(maxWidth: .infinity)
            arrow("chevron.right", label: String(localized: "Next")) { step(1) }
                .disabled(!canStepForward)
                .opacity(canStepForward ? 1 : 0.35)
        }
        .frame(height: 48)
        .background(Palette.background)
    }

    private func arrow(_ image: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Palette.accent)
                .frame(width: 54, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// Words on the calendar's banner.
    func bannerInk() -> some View {
        foregroundStyle(Palette.text)
    }
}
