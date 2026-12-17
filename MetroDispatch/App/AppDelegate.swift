import BackgroundTasks
import CarPlay
import UIKit
import UserNotifications

enum DeskTasks {
    static let refresh = "app.pscore.ems.refresh"
    static let processing = "app.pscore.ems.processing"
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: DeskTasks.refresh, using: nil) { task in
            self.complete(task) {
                GameStore.shared.enteredBackground()
                self.scheduleMaintenance()
            }
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: DeskTasks.processing, using: nil) { task in
            self.complete(task) {
                GameStore.shared.enteredBackground()
            }
        }
        AudioMix.configure()
        UNUserNotificationCenter.current().delegate = self
        scheduleMaintenance()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if connectingSceneSession.role == .carTemplateApplication {
            let config = UISceneConfiguration(name: "CarPlay", sessionRole: connectingSceneSession.role)
            config.sceneClass = CPTemplateApplicationScene.self
            config.delegateClass = CarPlaySceneDelegate.self
            return config
        }
        let config = UISceneConfiguration(name: "Phone", sessionRole: connectingSceneSession.role)
        config.delegateClass = PhoneSceneDelegate.self
        return config
    }

    private func scheduleMaintenance() {
        let refresh = BGAppRefreshTaskRequest(identifier: DeskTasks.refresh)
        refresh.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(refresh)

        let processing = BGProcessingTaskRequest(identifier: DeskTasks.processing)
        processing.requiresNetworkConnectivity = false
        processing.requiresExternalPower = false
        processing.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(processing)
    }

    private func complete(_ task: BGTask, work: @escaping () -> Void) {
        let gate = CompletionGate()
        task.expirationHandler = {
            gate.complete { task.setTaskCompleted(success: false) }
        }
        DispatchQueue.main.async {
            work()
            gate.complete { task.setTaskCompleted(success: true) }
        }
    }
}

private final class CompletionGate {
    private let lock = NSLock()
    private var done = false

    func complete(_ body: () -> Void) {
        lock.lock()
        if done {
            lock.unlock()
            return
        }
        done = true
        lock.unlock()
        body()
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
