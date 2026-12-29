import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.tintColor = UIColor(hex: 0x165DFF)
        window.rootViewController = makeRootViewController()
        self.window = window
        window.makeKeyAndVisible()
        NotifyService.shared.requestAuthorization()
    }

    private func makeRootViewController() -> UIViewController {
        let prefs = Prefs.shared
        if !prefs.token.isEmpty && prefs.autoLogin && !prefs.user.isEmpty && !prefs.getPwd().isEmpty {
            return MainViewController()
        }
        if !prefs.token.isEmpty {
            return MainViewController()
        }
        return LoginViewController()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        NotifyService.shared.startForegroundPolling()
        NotifyService.shared.pollOnceAsync()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        NotifyService.shared.stopForegroundPolling()
        NotifyService.shared.scheduleBackgroundRefresh()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        NotifyService.shared.stopForegroundPolling()
        NotifyService.shared.scheduleBackgroundRefresh()
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255,
                  alpha: alpha)
    }
}
