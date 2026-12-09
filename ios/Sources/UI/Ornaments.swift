import SwiftUI

// The few Vaishnava marks the interface carries, drawn in gold hairline:
// the Gaudiya tilak with its tulasi leaf (the app's sign) and the lotus that
// divides a page.

/// The Gaudiya tilak: two lines rising from the nose, joined below, over a
/// tulasi leaf. Drawn in a 22×30 box and scaled to its frame.
struct TilakMark: View {
    var color: Color = Palette.accent

    var body: some View {
        Canvas { context, size in
            let sx = size.width / 22, sy = size.height / 30
            var u = Path()
            u.move(to: CGPoint(x: 4 * sx, y: 2 * sy))
            u.addCurve(to: CGPoint(x: 11 * sx, y: 23.5 * sy),
                       control1: CGPoint(x: 4 * sx, y: 14 * sy), control2: CGPoint(x: 6.5 * sx, y: 21 * sy))
            u.addCurve(to: CGPoint(x: 18 * sx, y: 2 * sy),
                       control1: CGPoint(x: 15.5 * sx, y: 21 * sy), control2: CGPoint(x: 18 * sx, y: 14 * sy))
            context.stroke(u, with: .color(color),
                           style: StrokeStyle(lineWidth: 1.8 * min(sx, sy), lineCap: .round))
            var leaf = Path()
            leaf.move(to: CGPoint(x: 11 * sx, y: 23.5 * sy))
            leaf.addCurve(to: CGPoint(x: 11 * sx, y: 29 * sy),
                          control1: CGPoint(x: 8.8 * sx, y: 24.9 * sy), control2: CGPoint(x: 8.6 * sx, y: 27.7 * sy))
            leaf.addCurve(to: CGPoint(x: 11 * sx, y: 23.5 * sy),
                          control1: CGPoint(x: 13.4 * sx, y: 27.7 * sy), control2: CGPoint(x: 13.2 * sx, y: 24.9 * sy))
            context.fill(leaf, with: .color(color))
        }
        .aspectRatio(22 / 30, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The app's name as it heads Home: the tilak, then "Shravanam" in the serif.
struct AppWordmark: View {
    var body: some View {
        HStack(spacing: 9) {
            TilakMark().frame(height: 24)
            Text(verbatim: "Шраванам")
                .font(.serif(fixed: 20))
                .foregroundStyle(Palette.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Шраванам"))
        .accessibilityAddTraits(.isHeader)
    }
}

/// A lotus between two gold rules fading out to the sides: the break between
/// parts of a page.
struct LotusDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            LinearGradient(colors: [Palette.accent.opacity(0), Palette.accent.opacity(0.5)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
            Canvas { context, size in
                let sx = size.width / 34, sy = size.height / 14
                func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
                var path = Path()
                path.move(to: p(17, 1))
                path.addCurve(to: p(17, 13), control1: p(14, 4), control2: p(14, 9))
                path.addCurve(to: p(17, 1), control1: p(20, 9), control2: p(20, 4))
                path.move(to: p(17, 13))
                path.addCurve(to: p(8, 4), control1: p(13, 12), control2: p(9, 9))
                path.addCurve(to: p(17, 13), control1: p(12, 4), control2: p(15, 7))
                path.move(to: p(17, 13))
                path.addCurve(to: p(26, 4), control1: p(21, 12), control2: p(25, 9))
                path.addCurve(to: p(17, 13), control1: p(22, 4), control2: p(19, 7))
                path.move(to: p(2, 13)); path.addLine(to: p(32, 13))
                context.stroke(path, with: .color(Palette.accent), lineWidth: 1)
            }
            .frame(width: 34, height: 14)
            LinearGradient(colors: [Palette.accent.opacity(0.5), Palette.accent.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}
