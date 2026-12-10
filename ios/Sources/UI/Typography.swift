import SwiftUI

// One face, Saga's way.
//
// Everything is set in SF Pro, the iPhone's own face. Titles are heavy and
// tight, rows semibold over regular, captions small and grey. Sizes are free;
// weights are whatever the call asks for.

extension Font {
    /// A semantic text style, tracking Dynamic Type.
    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        .system(style, design: .default, weight: weight ?? (style == .headline ? .semibold : .regular))
    }

    /// The system face at a fixed point size, for chrome that mustn't grow.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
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
}
