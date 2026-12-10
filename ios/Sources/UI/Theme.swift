import SwiftUI
import CoreImage
import UIKit

/// The palette, after Saga: a deep, near-black stage the covers light up.
/// Content sits on `background`; cards and grouped panels on `surface`; text
/// in warm off-white. One accent, a warm amber, marks what's live or primary.
/// The app is dark only.
enum Palette {
    /// The stage behind every screen and list.
    static let background = rgb(0x0E0E10)
    /// Cards, grouped panels, the search field.
    static let surface = rgb(0x1A1A1D)
    /// A pressed row or a raised control on a surface.
    static let surfaceHigh = rgb(0x26262A)

    /// Primary actions, the playing lecture, progress, links.
    static let accent = rgb(0xF2A65A)
    /// Text and glyphs on an accent fill.
    static let onAccent = rgb(0x1A0F06)

    /// Titles and row text.
    static let text = rgb(0xF4F1EC)
    /// A row's second line (lecturers).
    static let detailText = rgb(0xC9C4BC)
    /// Running text: descriptions.
    static let bodyText = rgb(0xDAD5CD)
    /// Captions, counts, durations.
    static let secondaryText = rgb(0x948F87)
    /// Hairlines between rows and round covers.
    static let separator = Color.white.opacity(0.08)
    /// Destructive actions.
    static let destructive = rgb(0xFF6B5E)

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Screen and row styling

extension View {
    /// The stage behind a plain list (catalog, history, search…). Apply to the
    /// screen's root list. (`emptyRowHeight` is kept for callers.)
    func plainBackground(emptyRowHeight: CGFloat? = 44) -> some View {
        listSectionSpacing(0)
            .scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }

    /// The stage behind grouped lists (settings, pickers).
    func pinstripeBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }

    /// A plain-list row: the screen's side margins and a hairline that starts
    /// under the text. Apply to the rows, their `ForEach` or `Section`.
    func plainRow(background: Color = Palette.background) -> some View {
        padding(.horizontal, RowMetrics.margin)
            .listRowInsets(EdgeInsets())
            .listRowSeparatorTint(Palette.separator)
            .listRowBackground(background)
    }

    /// A list row that is the content's own: edge to edge, no hairline, and
    /// no background of its own (headers, chips, cards, shelves).
    func bareRow(insets: EdgeInsets = EdgeInsets(), background: Color = .clear) -> some View {
        listRowInsets(insets)
            .listRowSeparator(.hidden)
            .listRowBackground(background)
    }

    /// A cover's finish: rounded corners, a light glass rim on the inside of
    /// the edge, and a soft shadow. Apply to a `CoverImage`. Drawn as one
    /// bitmap (see `flattened`), so a list of covers scrolls without
    /// compositing a shadow and a blend for each of them on every frame.
    func bookCover(corner: CGFloat = 6) -> some View {
        bookFinish(corner: corner).flattened(margin: 16)
    }

    /// `bookCover` before it is flattened, for a caller that adds its own glow
    /// first and flattens the whole.
    func bookFinish(corner: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return clipShape(shape)
            .overlay { GlassRim(shape: shape, width: corner >= 10 ? 1 : 0.75) }
            .background { shape.fill(.black).shadow(color: .black.opacity(0.45), radius: 6, y: 3) }
    }

    /// A round photo's finish: the same glass rim on a circle, as one bitmap.
    func photoRim(width: CGFloat = 0.75) -> some View {
        photoFinish(width: width).flattened()
    }

    /// `photoRim` before it is flattened.
    func photoFinish(width: CGFloat) -> some View {
        clipShape(Circle())
            .overlay { GlassRim(shape: Circle(), width: width) }
    }

    /// A small cover in a row: the same finish with a smaller corner.
    func coverShadow() -> some View {
        bookCover(corner: 4)
    }

    /// Renders the view into one bitmap that is redrawn only when the view
    /// changes. Scrolling then moves a single plain layer instead of having
    /// the GPU redo the view's clips, blends, shadows and blurs on every
    /// frame. `margin` leaves room round the view for a shadow, which the
    /// bitmap would otherwise cut off at the view's edge.
    func flattened(margin: CGFloat = 0) -> some View {
        padding(margin).drawingGroup().padding(-margin)
    }
}

/// The light edge round a picture, like a pane of glass catching the light:
/// a bright line along the top-left that thins to almost nothing at the
/// bottom-right, where a faint second light comes back. Drawn inside the
/// edge and lightened onto the picture, so it shows on dark and pale covers
/// alike without a hard frame.
struct GlassRim<S: InsettableShape>: View {
    let shape: S
    var width: CGFloat = 1

    var body: some View {
        shape
            .strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.45), location: 0),
                                                 .init(color: .white.opacity(0.12), location: 0.35),
                                                 .init(color: .white.opacity(0.04), location: 0.7),
                                                 .init(color: .white.opacity(0.18), location: 1)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing),
                          lineWidth: width)
            .blendMode(.plusLighter)
            // A faint dark line just inside it, so the light reads as an
            // edge on a pale cover too.
            .overlay {
                shape.inset(by: width).strokeBorder(.black.opacity(0.18), lineWidth: 0.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Cover tint

/// The colour a cover glows with: its average, lifted to a rich mid-tone so a
/// pale or near-black cover still tints the stage. Behind the player and the
/// topic page, so each topic brings its own light.
@MainActor
final class CoverTint: ObservableObject {
    @Published private(set) var color: Color = CoverTint.fallback

    static let fallback = Palette.rgb(0x3A2A20)
    private static var cache: [URL: Color] = [:]
    nonisolated private static let context = CIContext(options: [.workingColorSpace: NSNull()])
    private var url: URL?

    func load(_ url: URL?) {
        guard url != self.url else { return }
        self.url = url
        guard let url else { color = Self.fallback; return }
        if let cached = Self.cache[url] { color = cached; return }
        Task {
            guard let (_, data) = await [url].firstAvailableData() else { return }
            let tint = await Task.detached(priority: .utility) { Self.average(data) }.value
            guard let tint, self.url == url else { return }
            Self.cache[url] = tint
            withAnimation(.easeInOut(duration: 0.4)) { color = tint }
        }
    }

    nonisolated private static func average(_ data: Data) -> Color? {
        guard let image = CIImage(data: data) else { return nil }
        let filter = CIFilter(name: "CIAreaAverage",
                              parameters: [kCIInputImageKey: image, kCIInputExtentKey: CIVector(cgRect: image.extent)])
        guard let output = filter?.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: nil)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
                blue: CGFloat(pixel[2]) / 255, alpha: 1).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        // Rich but dark enough for light text on top of it.
        return Color(hue: Double(h), saturation: Double(min(max(s * 1.25, 0.35), 0.8)),
                     brightness: Double(min(max(b, 0.32), 0.46)))
    }
}

/// The cover stretched past its frame and blurred into soft colour: the
/// backdrop wherever a topic is the subject (player, topic page, the Continue
/// card, the mini player). The tint lies under it until the cover loads.
struct BlurredCover: View {
    let url: URL?
    let color: Color
    /// How soft: the player blurs hardest, small cards need less to stay lit.
    var radius: CGFloat = 70

    var body: some View {
        GeometryReader { geo in
            let side = max(geo.size.width, geo.size.height) * 1.25
            CoverImage(url: url, size: side, corner: 0, placeholder: .none)
                .blur(radius: radius, opaque: true)
                .saturation(1.5)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                // Blurred once into a bitmap, not by the GPU on every frame
                // the page scrolls or the record turns over it.
                .drawingGroup()
        }
        .background(color)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// How far a page is scrolled. Observable on its own so the scroll's every
/// frame redraws only the views that read it (the glow's offset, the bar's
/// title), never the page.
@Observable
final class PageScroll {
    var y: CGFloat = 0
}

/// A page's picture blurred into soft colour behind its head (the topic's
/// cover, the lecturer's photo), carried up with the head as the page scrolls
/// and fading into the stage before the sections start.
struct ScrollingGlow: View {
    let url: URL?
    let color: Color
    let scroll: PageScroll
    /// How far down the glow reaches, as a share of the height.
    var reach: CGFloat = 0.62

    var body: some View {
        GeometryReader { geo in
            BlurredCover(url: url, color: color)
                .overlay { Color.black.opacity(0.3) }
                // Fades into the stage: the same as masking it over the
                // stage behind, without an offscreen mask on every frame.
                .overlay {
                    LinearGradient(stops: [.init(color: Palette.background.opacity(0), location: 0),
                                           .init(color: Palette.background.opacity(0), location: 0.45),
                                           .init(color: Palette.background, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: geo.size.height * reach + geo.safeAreaInsets.top)
                .frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
        }
        // Pulled down past the top, it stays put rather than leave a gap.
        .modifier(ScrollRide(scroll: scroll))
        .background(Palette.background.ignoresSafeArea())
    }

    /// Reads the scroll on its own, so each frame of it moves the glow
    /// without rebuilding it.
    private struct ScrollRide: ViewModifier {
        let scroll: PageScroll

        func body(content: Content) -> some View {
            content.offset(y: -max(scroll.y, 0))
        }
    }
}

/// A page's title in the bar, shown only once the page's own title (in its
/// head) has scrolled under the bar. Reads the scroll itself, so the page
/// isn't rebuilt on every frame of it.
struct ScrollRevealedTitle: View {
    let title: String
    let scroll: PageScroll
    /// How far the page scrolls before the title shows.
    let after: CGFloat

    var body: some View {
        let shown = scroll.y > after
        ClassicTitle(title)
            .opacity(shown ? 1 : 0)
            .animation(.easeOut(duration: 0.2), value: shown)
    }
}

/// The player's backdrop: the blurred cover over the whole screen, darkened
/// toward the bottom so the controls read on it.
struct CoverBlur: View {
    let url: URL?
    let color: Color

    var body: some View {
        BlurredCover(url: url, color: color)
            .overlay {
                LinearGradient(stops: [.init(color: .black.opacity(0.25), location: 0),
                                       .init(color: .black.opacity(0.45), location: 0.55),
                                       .init(color: Palette.background.opacity(0.92), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// The ground behind grouped lists and pages: the stage. (The name stays from
/// the pinstripe it once was.)
struct PinstripeBackground: View {
    var body: some View {
        Palette.background
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}
