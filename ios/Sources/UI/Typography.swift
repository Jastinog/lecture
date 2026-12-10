import SwiftUI
import UIKit

// One face, Saga's way.
//
// Everything is set in SF Pro, the iPhone's own face. Titles are heavy and
// tight, rows semibold over regular, captions small and grey. Sizes are free;
// weights are whatever the call asks for.

enum TypeScale {
    /// Kept as a seam: sizes are no longer snapped to a scale.
    static func snap(_ size: CGFloat) -> CGFloat { size }

    /// Kept as a seam: weights pass through.
    static func weight(_ weight: Font.Weight) -> Font.Weight { weight }

    static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .black: return .black
        case .heavy: return .heavy
        case .bold: return .bold
        case .semibold: return .semibold
        case .medium: return .medium
        case .light: return .light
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

    /// Titles: screen, page and lecture names. Heavy and tight.
    static func serif(_ size: CGFloat, weight: Font.Weight = .heavy,
                      relativeTo style: Font.TextStyle = .title2) -> Font {
        helvetica(size, weight: weight, relativeTo: style)
    }

    /// A title at a fixed size (bar titles).
    static func serif(fixed size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        helvetica(size, weight: weight)
    }

    /// The system face at a fixed point size, for chrome that mustn't grow.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// Big screen titles: heavy and tight.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy)
    }

    // Row type. Grouped rows use `groupedLabel` with `groupedValue` beside it;
    // media rows stack title, subtitle and detail.
    static let rowLabel = app(.body, weight: .semibold)
    static let groupedLabel = app(.body)
    static let groupedValue = app(.body)
    static let rowTitle = app(.callout, weight: .semibold)
    static let rowSubtitle = app(.subheadline)
    static let rowDetail = app(.footnote)
    static let rowCaption = app(.caption)

    /// The small capitals over a card or a group: tracked a little.
    static let label = app(.caption, weight: .heavy)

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
        UIFont.systemFont(ofSize: size, weight: weight)
    }
}
