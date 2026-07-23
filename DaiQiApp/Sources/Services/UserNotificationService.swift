@preconcurrency import UserNotifications
import Foundation

actor UserNotificationService: NotificationScheduling {
    static let categoryIdentifier = "DAIQI_DEPARTURE_REMINDER"
    private let center: UNUserNotificationCenter
    private let calendar: Calendar

    init(
        center: UNUserNotificationCenter = .current(),
        calendar: Calendar = .current
    ) {
        self.center = center
        self.calendar = calendar
    }

    func authorizationStatus() async -> ReminderAuthorizationStatus {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .ephemeral:
            return .authorized
        case .provisional:
            return .provisional
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .badge, .sound])
    }

    func rebuildSchedule(_ input: NotificationScheduleInput) async throws {
        await cancelSchedule(activityID: input.activityID)
        guard input.remindersEnabled else { return }

        let candidates = ReminderScheduleBuilder.build(input: input)
        for candidate in candidates {
            let content = UNMutableNotificationContent()
            content.title = candidate.title
            content.body = candidate.body
            content.sound = .default
            content.categoryIdentifier = Self.categoryIdentifier
            content.userInfo = [
                "activityID": input.activityID.uuidString,
                "route": "departure-check"
            ]
            if candidate.deliveryLevel == .timeSensitive {
                content.interruptionLevel = .timeSensitive
            }

            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: candidate.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try await center.add(UNNotificationRequest(
                identifier: candidate.id,
                content: content,
                trigger: trigger
            ))
        }
    }

    func cancelSchedule(activityID: UUID) async {
        let prefix = "daiqi.\(activityID.uuidString)."
        let pending = await center.pendingNotificationRequests()
        let identifiers = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
