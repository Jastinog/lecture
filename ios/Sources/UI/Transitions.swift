import SwiftUI
import UIKit

/// Screens with their own back key (the player) hide the system one, which
/// switches off the edge swipe; keep it working.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // Not while a push or pop is still sliding: a swipe begun then wedges the stack.
        viewControllers.count > 1 && transitionCoordinator == nil
    }
}

extension View {
    /// A screen that hides the tab bar (and the mini player over it): the
    /// player and the screens it pushes.
    func hidesTabBar() -> some View {
        modifier(TabBarHiding())
    }
}

/// How many screens that hide the tab bar are on screen. The mini player, the
/// bar's accessory, isn't hidden with it, so the root leaves it out while this
/// is above zero.
@MainActor
final class TabBarVisibility: ObservableObject {
    static let shared = TabBarVisibility()
    @Published private(set) var hiders = 0

    var showsAccessory: Bool { hiders == 0 }

    fileprivate func add() { hiders += 1 }
    fileprivate func remove() { hiders = max(hiders - 1, 0) }
}

private struct TabBarHiding: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .tabBar)
            .onAppear { TabBarVisibility.shared.add() }
            .onDisappear { TabBarVisibility.shared.remove() }
    }
}
