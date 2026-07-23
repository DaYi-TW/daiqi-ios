@preconcurrency import UserNotifications
import UIKit

private enum DaiQiNotificationAction {
    static let openCheck = "DAIQI_OPEN_CHECK"
    static let snooze = "DAIQI_SNOOZE_15"
    static let reportProblem = "DAIQI_REPORT_PROBLEM"
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let category = UNNotificationCategory(
            identifier: UserNotificationService.categoryIdentifier,
            actions: [
                UNNotificationAction(
                    identifier: DaiQiNotificationAction.openCheck,
                    title: "開啟總檢查",
                    options: [.foreground]
                ),
                UNNotificationAction(
                    identifier: DaiQiNotificationAction.snooze,
                    title: "15 分鐘後提醒",
                    options: []
                ),
                UNNotificationAction(
                    identifier: DaiQiNotificationAction.reportProblem,
                    title: "回報問題",
                    options: [.foreground]
                )
            ],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(
            name: "Default Configuration",
            sessionRole: connectingSceneSession.role
        )
        configuration.delegateClass = PrototypeSceneDelegate.self
        return configuration
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        if response.actionIdentifier == DaiQiNotificationAction.snooze {
            let snoozedContent = content.mutableCopy() as? UNMutableNotificationContent
            snoozedContent?.title = "再次提醒：\(content.title)"
            if let snoozedContent {
                let activityID = content.userInfo["activityID"] as? String ?? "unknown"
                let request = UNNotificationRequest(
                    identifier: "daiqi.\(activityID).snooze.\(UUID().uuidString)",
                    content: snoozedContent,
                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: 15 * 60, repeats: false)
                )
                try? await center.add(request)
            }
            return
        }

        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier
                || response.actionIdentifier == DaiQiNotificationAction.openCheck
                || response.actionIdentifier == DaiQiNotificationAction.reportProblem else { return }
        await MainActor.run {
            NotificationCenter.default.post(
                name: .daiQiRouteRequested,
                object: nil,
                userInfo: content.userInfo
            )
        }
    }
}
