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
    private static var hostView: UIView?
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
        let appsTitles: Set<String> = [lcLocalized("lc.tabView.apps"), "Apps", "App"]
        if let items = tabBar.tabBar.items {
            for (index, item) in items.enumerated() {
                if let title = item.title, appsTitles.contains(title) {
                    tabBar.selectedIndex = index
                    return true
                }
            }
        }
        if let controllers = tabBar.viewControllers {
            for (index, controller) in controllers.enumerated() {
                if let title = controller.tabBarItem.title, appsTitles.contains(title) {
                    tabBar.selectedIndex = index
                    return true
                }
            }
        }
        if #available(iOS 18.0, *) {
            for (index, tab) in tabBar.tabs.enumerated() {
                if appsTitles.contains(tab.title) {
                    tabBar.selectedIndex = index
                    return true
                }
            }
        }
        let count = tabCount(tabBar)
        if count >= 4 {
            // Primary LiveContainer: Sources, Apps, Tweaks, Settings [, Search]
            tabBar.selectedIndex = 1
            return true
        }
        if count >= 2 {
            // Secondary LiveContainer (multi-LC): Apps, Settings [, Search]
            tabBar.selectedIndex = 0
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
        guard let hosting, let hostView else { return }
        if hosting.view.superview !== hostView {
            hostView.addSubview(hosting.view)
        }
        hosting.view.frame = hostView.bounds
        hostView.bringSubviewToFront(hosting.view)
        hosting.view.isHidden = false
        SourceStore.shared.loadIfNeeded()
    }

    private static func setVisible(_ visible: Bool) {
        hosting?.view.isHidden = !visible
    }

    private static func attachIfNeeded(to host: UIViewController) {
        if hostController === host, let hosting, hosting.parent === host,
           let hostView, hosting.view.superview === hostView {
            return
        }
        if let old = hosting {
            old.willMove(toParent: nil)
            old.view.removeFromSuperview()
            old.removeFromParent()
        }
        let rootView = SourcesHomeView(store: SourceStore.shared, handler: CardSourcesURLHandler.shared)
        let controller = UIHostingController(rootView: rootView)
        controller.view.backgroundColor = .systemGroupedBackground
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addChild(controller)
        host.view.addSubview(controller.view)
        controller.view.frame = host.view.bounds
        controller.didMove(toParent: host)
        hosting = controller
        hostController = host
        hostView = host.view
        NSLog("[CardSources] overlay attached to %@", NSStringFromClass(type(of: host)))
    }

    private static func selectedTabIsSources(_ tabBar: UITabBarController) -> Bool {
        let sourcesTitles: Set<String> = [lcLocalized("lc.tabView.sources"), "Sources", "源"]
        if let title = tabBar.selectedViewController?.tabBarItem.title, !title.isEmpty {
            if sourcesTitles.contains(title) { return true }
        }
        if let title = tabBar.selectedViewController?.title, !title.isEmpty,
           sourcesTitles.contains(title) {
            return true
        }
        if #available(iOS 18.0, *) {
            if let title = tabBar.selectedTab?.title, !title.isEmpty,
               sourcesTitles.contains(title) {
                return true
            }
            let index = tabBar.selectedIndex
            if index >= 0, index < tabBar.tabs.count {
                let title = tabBar.tabs[index].title
                if !title.isEmpty, sourcesTitles.contains(title) { return true }
            }
            if let items = tabBar.tabBar.items,
               tabBar.selectedIndex >= 0, tabBar.selectedIndex < items.count {
                if let title = items[tabBar.selectedIndex].title, !title.isEmpty,
                   sourcesTitles.contains(title) {
                    return true
                }
            }
        }
        if let navigation = tabBar.selectedViewController as? UINavigationController {
            let title = navigation.topViewController?.navigationItem.title
                ?? navigation.navigationBar.topItem?.title
            if let title, !title.isEmpty, sourcesTitles.contains(title) {
                return true
            }
        }
        // Same fallback as LCSourcesGrid: in 3.8.0 the built-in Sources tab is
        // always first in the primary LiveContainer. Secondary LiveContainer
        // (multi-LC) hides Sources/Tweaks and has only 2 tabs, so requiring at
        // least 4 tabs avoids covering its Apps tab.
        return tabBar.selectedIndex == 0 && tabCount(tabBar) >= 4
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

    private static func tabCount(_ tabBar: UITabBarController) -> Int {
        var count = tabBar.viewControllers?.count ?? 0
        if #available(iOS 18.0, *) {
            count = max(count, tabBar.tabs.count)
        }
        return count
    }

    private static func lcLocalized(_ key: String) -> String {
        let main = NSLocalizedString(key, comment: "")
        if main != key { return main }
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
           let english = Bundle(path: path) {
            let value = english.localizedString(forKey: key, value: nil, table: nil)
            if value != key { return value }
        }
        return key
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
