import SwiftUI
import UIKit

/// Receives `livecontainer://source?...` URLs from the host and forwards them
/// to the Sources tab. ObjC entry passes `[CardSourcesURLHandler shared]` to
/// `-[LCUITweakHelper registerURLHandlerForHost:handler:]`.
@objc(CardSourcesURLHandler)
@MainActor
public final class CardSourcesURLHandler: NSObject, ObservableObject {
    @objc public static let shared = CardSourcesURLHandler()

    @Published var pendingURL: URL?

    @objc public func handleURL(_ url: URL) {
        guard let helper = NSClassFromString("LCUITweakHelper") as? LCUITabSelection.Type,
              helper.selectTab("sources") else { return }
        pendingURL = url
    }
}

/// Entry points called from Entry.m (`__attribute__((constructor))`).
@objc(CardSourcesBridge)
public final class CardSourcesBridge: NSObject {
    @MainActor
    @objc public static func makeRootViewController() -> UIViewController {
        let root = SourcesHomeView(store: SourceStore.shared, handler: CardSourcesURLHandler.shared)
        let controller = UIHostingController(rootView: root)
        controller.view.backgroundColor = .systemGroupedBackground
        return controller
    }

    @MainActor
    @objc public static func makeSettingsViewController() -> UIViewController {
        UIHostingController(rootView: NavigationStack { AddOnSettingsView(store: SourceStore.shared) })
    }
}
