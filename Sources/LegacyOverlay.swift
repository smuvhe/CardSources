import SwiftUI
import UIKit

/// LiveContainer 3.8.0 has no UIAddOns/LCUITweakHelper API. The supported way
/// to run code inside the host there is the "inject tweaks into LiveContainer
/// itself" (`LCLoadTweaksToSelf`) mode: TweakLoader dlopens every dylib in
/// `Documents/Tweaks` into the host process.
///
/// This class watches the host's UITabBarController and, whenever the built-in
/// Sources tab is selected, puts our SwiftUI root over that tab's view.
/// The same technique is used by other 3.8.0 host tweaks (swizzle
/// UIViewController / UITabBarController lifecycle and overlay the tab).
@MainActor
@objc(CardSourcesOverlay)
public final class CardSourcesOverlay: NSObject {
    private static var hosting: UIHostingController<SourcesHomeView>?
    private static var hostController: UIViewController?
    private static var refreshScheduled = false

    /// Called from the swizzled UIKit methods in Entry.m.
    @objc public static func refreshOverlay() {
        guard !refreshScheduled else { return }
        refreshScheduled = true
        DispatchQueue.main.async {
            refreshScheduled = false
            syncNow()
        }
    }

    /// Switch to the host's Apps tab before posting InstallAppNotification.
    /// Returns false when the tab bar or the Apps tab cannot be found.
    @discardableResult
    static func selectAppsTab() -> Bool {
        guard let tabBar = findTabBarController(from: keyWindow()?.rootViewController) else {
            return false
        }
        let localized = NSLocalizedString("lc.tabView.apps", comment: "")
        let titles = Set([localized, "搴旂敤", "Apps"])
        if let items = tabBar.tabBar.items {
            for (index, item) in items.enumerated() {
                if let title = item.title, titles.contains(title) {
                    tabBar.selectedIndex = index
                    return true
                }
            }
        }
        if let controllers = tabBar.viewControllers {
            for (index, controller) in controllers.enumerated() {
                if let title = controller.tabBarItem.title, titles.contains(title) {
                    tabBar.selectedIndex = index
                    return true
                }
            }
        }
        if tabBar.viewControllers?.count ?? 0 > 1 {
            tabBar.selectedIndex = 1
            return true
        }
        return false
    }

    // MARK: - Sync

    private static func syncNow() {
        guard let root = keyWindow()?.rootViewController,
              let tabBar = findTabBarController(from: root) else {
            setVisible(false)
            return
        }
        guard selectedTabIsSources(tabBar) else {
            setVisible(false)
            return
        }
        guard let host = hostController(from: tabBar), host.isViewLoaded else { return }

        attachIfNeeded(to: host)
        guard let hosting else { return }
        if hosting.view.superview != host.view {
            host.view.addSubview(hosting.view)
        }
        hosting.view.frame = host.view.bounds
        host.view.bringSubviewToFront(hosting.view)
        hosting.view.isHidden = false
        SourceStore.shared.loadIfNeeded()
    }

    private static func setVisible(_ visible: Bool) {
        hosting?.view.isHidden = !visible
    }

    private static func attachIfNeeded(to host: UIViewController) {
        if hostController === host, let hosting, hosting.parent === host {
            return
        }
        if let old = hosting {
            old.willMove(toParent: nil)
            old.view.removeFromSuperview()
            old.removeFromParent()
        }
        let root = SourcesHomeView(store: SourceStore.shared, handler: CardSourcesURLHandler.shared)
        let controller = UIHostingController(rootView: root)
        controller.view.backgroundColor = .systemGroupedBackground
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addChild(controller)
        host.view.addSubview(controller.view)
        controller.view.frame = host.view.bounds
        controller.didMove(toParent: host)
        hosting = controller
        hostController = host
    }

    private static func selectedTabIsSources(_ tabBar: UITabBarController) -> Bool {
        let sourcesTitle = NSLocalizedString("lc.tabView.sources", comment: "")
        let titles = Set([sourcesTitle, "婧?, "Sources"])
        if let title = tabBar.selectedViewController?.tabBarItem.title,
           !title.isEmpty {
            // A real title is authoritative (in particular "Search"/"鎼滅储"
            // on iOS 26+ must not be treated as the Sources tab).
            return titles.contains(title)
        }
        if let title = tabBar.selectedViewController?.title, !title.isEmpty {
            return titles.contains(title)
        }
        return tabBar.selectedIndex == 0
    }

    private static func hostController(from tabBar: UITabBarController) -> UIViewController? {
        guard let selected = tabBar.selectedViewController else { return nil }
        if let navigation = selected as? UINavigationController {
            return navigation.topViewController ?? navigation
        }
        if let navigation = selected.navigationController {
            return navigation.topViewController ?? selected
        }
        return selected
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let preferred = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        if let window = preferred?.windows.first(where: { $0.isKeyWindow }) {
            return window
        }
        if let window = preferred?.windows.first {
            return window
        }
        return UIApplication.shared.windows.first(where: { $0.isKeyWindow })
            ?? UIApplication.shared.windows.first
    }

    private static func findTabBarController(from controller: UIViewController?, depth: Int = 0) -> UITabBarController? {
        guard let controller, depth < 8 else { return nil }
        if let tabBar = controller as? UITabBarController { return tabBar }
        if let tabBar = controller.tabBarController { return tabBar }
        for child in controller.children {
            if let found = findTabBarController(from: child, depth: depth + 1) {
                return found
            }
        }
        return nil
    }
}
