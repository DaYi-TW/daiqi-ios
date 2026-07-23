import Foundation

enum ReminderDeliveryLevel: Sendable, Equatable {
    case active
    case timeSensitive
}

struct ReminderCandidate: Identifiable, Sendable, Equatable {
    let id: String
    let fireDate: Date
    let title: String
    let body: String
    let deliveryLevel: ReminderDeliveryLevel
}

enum ReminderScheduleBuilder {
    private struct Rule {
        let key: String
        let secondsBeforeDeparture: TimeInterval
        let shouldSchedule: (NotificationScheduleInput) -> Bool
        let content: (NotificationScheduleInput) -> (String, String)
        let deliveryLevel: ReminderDeliveryLevel
    }

    static func build(
        input: NotificationScheduleInput,
        now: Date = Date()
    ) -> [ReminderCandidate] {
        guard input.remindersEnabled else { return [] }

        let rules = [
            Rule(
                key: "important-72h",
                secondsBeforeDeparture: 72 * 60 * 60,
                shouldSchedule: { $0.unresolvedImportantCount > 0 },
                content: { input in
                    ("重要物品還沒備妥", importantBody(input, prefix: "出發前三天，先處理"))
                },
                deliveryLevel: .active
            ),
            Rule(
                key: "all-24h",
                secondsBeforeDeparture: 24 * 60 * 60,
                shouldSchedule: { $0.unpreparedCount > 0 },
                content: { input in
                    ("明天就要出發", "還有 \(input.unpreparedCount) 件物品尚未備妥，現在確認會比較安心。")
                },
                deliveryLevel: .active
            ),
            Rule(
                key: "loading-6h",
                secondsBeforeDeparture: 6 * 60 * 60,
                shouldSchedule: { $0.unloadedCount > 0 },
                content: { input in
                    ("可以開始裝載了", "還有 \(input.unloadedCount) 件物品尚未放入行李或車輛。")
                },
                deliveryLevel: .active
            ),
            Rule(
                key: "important-2h",
                secondsBeforeDeparture: 2 * 60 * 60,
                shouldSchedule: { $0.unresolvedImportantCount > 0 },
                content: { input in
                    ("重要物品需要確認", importantBody(input, prefix: "出發前兩小時，請確認"))
                },
                deliveryLevel: .timeSensitive
            ),
            Rule(
                key: "leader-1h",
                secondsBeforeDeparture: 60 * 60,
                shouldSchedule: { $0.unresolvedImportantCount > 0 },
                content: { input in
                    ("請處理未完成的重要物品", "還有 \(input.unresolvedImportantCount) 件沒有完成裝載或複核。")
                },
                deliveryLevel: .timeSensitive
            ),
            Rule(
                key: "final-30m",
                secondsBeforeDeparture: 30 * 60,
                shouldSchedule: { $0.unresolvedImportantCount > 0 },
                content: { input in
                    ("出發前最後確認", importantBody(input, prefix: "還差"))
                },
                deliveryLevel: .timeSensitive
            ),
            Rule(
                key: "departure",
                secondsBeforeDeparture: 0,
                shouldSchedule: { $0.unresolvedImportantCount > 0 },
                content: { input in
                    ("進行出發前總檢查", "\(input.unresolvedImportantCount) 件重要物品需要複核或留下領隊決定。")
                },
                deliveryLevel: .timeSensitive
            )
        ]

        var candidates = rules.compactMap { rule -> ReminderCandidate? in
            guard rule.shouldSchedule(input) else { return nil }
            let fireDate = input.departureAt.addingTimeInterval(-rule.secondsBeforeDeparture)
            guard fireDate > now else { return nil }
            let content = rule.content(input)
            return ReminderCandidate(
                id: identifier(activityID: input.activityID, key: rule.key),
                fireDate: fireDate,
                title: content.0,
                body: content.1,
                deliveryLevel: rule.deliveryLevel
            )
        }

        if input.unresolvedImportantCount > 0 {
            let escalationMinutes = [15, 30, 60, 120]
            for minutes in escalationMinutes {
                let fireDate = input.departureAt.addingTimeInterval(TimeInterval(minutes * 60))
                guard fireDate > now else { continue }
                candidates.append(ReminderCandidate(
                    id: identifier(activityID: input.activityID, key: "overdue-\(minutes)m"),
                    fireDate: fireDate,
                    title: "重要物品仍待處理",
                    body: "請開啟「\(input.activityTitle)」完成複核，或由領隊留下出發決定。",
                    deliveryLevel: .timeSensitive
                ))
            }
        }

        return candidates.sorted { $0.fireDate < $1.fireDate }
    }

    private static func identifier(activityID: UUID, key: String) -> String {
        "daiqi.\(activityID.uuidString).\(key)"
    }

    private static func importantBody(
        _ input: NotificationScheduleInput,
        prefix: String
    ) -> String {
        guard !input.hidesItemNames, !input.unresolvedImportantNames.isEmpty else {
            return "\(prefix) \(input.unresolvedImportantCount) 件重要物品。"
        }

        let names = input.unresolvedImportantNames.prefix(2).joined(separator: "、")
        let remaining = max(input.unresolvedImportantCount - 2, 0)
        return remaining == 0
            ? "\(prefix)\(names)。"
            : "\(prefix)\(names)等 \(input.unresolvedImportantCount) 件。"
    }
}

@MainActor
enum NotificationScheduleSnapshot {
    static func make(
        activity: TripActivity,
        items: [PackingItem],
        hidesItemNames: Bool
    ) -> NotificationScheduleInput {
        let unresolvedImportant = items.filter {
            $0.importance == .important && !$0.isDepartureResolved
        }

        return NotificationScheduleInput(
            activityID: activity.id,
            activityTitle: activity.title,
            departureAt: activity.departureAt,
            remindersEnabled: activity.remindersEnabled && activity.status != .departed,
            hidesItemNames: hidesItemNames,
            unpreparedCount: items.filter { !$0.isPreparedForLoading }.count,
            unloadedCount: items.filter { !$0.isLoadingComplete }.count,
            unresolvedImportantCount: unresolvedImportant.count,
            unresolvedImportantNames: unresolvedImportant.map(\.name)
        )
    }
}
