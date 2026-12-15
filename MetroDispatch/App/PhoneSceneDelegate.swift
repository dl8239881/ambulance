import SwiftUI
import UIKit

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.overrideUserInterfaceStyle = previewStyle()
        window.rootViewController = UIHostingController(
            rootView: RootView().environmentObject(GameStore.shared)
        )
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        GameStore.shared.enteredBackground()
    }

    /// Screenshot runs pass `-ui-appearance light|dark`. A normal launch stays `.unspecified` and follows the system.
    private func previewStyle() -> UIUserInterfaceStyle {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "-ui-appearance"), args.index(after: flag) < args.endIndex else { return .unspecified }
        switch args[args.index(after: flag)] {
        case "dark": return .dark
        case "light": return .light
        default: return .unspecified
        }
    }
}
