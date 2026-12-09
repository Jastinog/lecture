import SwiftUI
import UIKit

// One face, one scale.
//
// Everything is set in SF Pro, the iPhone's own face, which reads best at
// every size. Sizes come from a short scale — 11, 12, 13, 15, 17, 20, 22,
// 28 — and weights are regular, medium or semibold, nothing heavier. The
// helpers below snap whatever size or weight a call asks for onto that scale,
// so two screens never set the same kind of text two ways.

enum TypeScale {
    static let steps: [CGFloat] = [11, 12, 13, 15, 17, 20, 22, 28]

    /// The nearest step of the scale (the smaller on a tie).
    static func snap(_ size: CGFloat) -> CGFloat {
        steps.min { abs($0 - size) < abs($1 - size) || (abs($0 - size) == abs($1 - size) && $0 < $1) } ?? size
    }

    /// Regular, medium or semibold: bold and heavier read as semibold, light
    /// and thinner as regular.
    static func weight(_ weight: Font.Weight) -> Font.Weight {
        switch weight {
        case .bold, .heavy, .black, .semibold: return .semibold
        case .medium: return .medium
        default: return .regular
        }
    }

    static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch self.weight(weight) {
        case .semibold: return .semibold
        case .medium: return .medium
        default: return .regular
        }
    }
}

extension Font {
    /// A semantic text style, tracking Dynamic Type.
    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        let w = weight ?? (style == .headline ? .semibold : .regular)
        return .system(style, design: .default, weight: TypeScale.weight(w))
    }

    /// A size off the scale, fixed: the bars, buttons and badges, which keep
    /// their size as the system's chrome does. (Named for the face it replaced.)
    static func helvetica(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: TypeScale.snap(size), weight: TypeScale.weight(weight))
    }

    /// A size off the scale, grown with Dynamic Type as `style` is: content.
    static func helvetica(_ size: CGFloat, weight: Font.Weight = .regular,
                          relativeTo style: Font.TextStyle) -> Font {
        .system(size: scaled(TypeScale.snap(size), style), weight: TypeScale.weight(weight))
    }

    /// Titles: screen, page and lecture names. The same face as the rest,
    /// semibold and from the top of the scale.
    static func serif(_ size: CGFloat, weight: Font.Weight = .semibold,
                      relativeTo style: Font.TextStyle = .title2) -> Font {
        helvetica(size, weight: weight, relativeTo: style)
    }

    /// A title at a fixed size (bar titles).
    static func serif(fixed size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        helvetica(size, weight: weight)
    }

    // Row type. Grouped rows use `groupedLabel` with `groupedValue` beside it;
    // media rows stack title, subtitle and detail.
    static let rowLabel = app(.body, weight: .medium)
    static let groupedLabel = app(.body)
    static let groupedValue = app(.body)
    static let rowTitle = app(.body, weight: .medium)
    static let rowSubtitle = app(.subheadline)
    static let rowDetail = app(.footnote)
    static let rowCaption = app(.footnote)

    /// The small capitals over a section: tracked wide (`.tracking(2)`).
    static let label = helvetica(12, weight: .semibold)

    /// `size` as Dynamic Type scales `style` at the current text size.
    static func scaled(_ size: CGFloat, _ style: Font.TextStyle) -> CGFloat {
        UIFontMetrics(forTextStyle: style.uiKit).scaledValue(for: size)
    }
}

extension Font.TextStyle {
    var uiKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .body: return .body
        case .callout: return .callout
        case .subheadline: return .subheadline
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        @unknown default: return .body
        }
    }
}

extension UIFont {
    /// A title for UIKit (the navigation bar's), on the same scale.
    static func serif(_ size: CGFloat, weight: UIFont.Weight = .semibold) -> UIFont {
        UIFont.systemFont(ofSize: TypeScale.snap(size), weight: weight == .bold ? .semibold : weight)
    }
}
