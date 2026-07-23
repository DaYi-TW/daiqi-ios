import Foundation
import Testing
@testable import DaiQi

struct ReminderScheduleTests {
    @Test
    func fullRiskScheduleUsesUniqueIdentifiersAndEscalatesAfterDeparture() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let input = NotificationScheduleInput(
            activityID: UUID(uuidString: "A23EC9FD-7932-43B5-929A-28CA211664EA")!,
            activityTitle: "山區露營",
            departureAt: now.addingTimeInterval(100 * 60 * 60),
            remindersEnabled: true,
            hidesItemNames: false,
            unpreparedCount: 8,
            unloadedCount: 10,
            unresolvedImportantCount: 3,
            unresolvedImportantNames: ["急救包", "常用藥", "帳篷"]
        )

        let candidates = ReminderScheduleBuilder.build(input: input, now: now)

        #expect(candidates.count == 11)
        #expect(Set(candidates.map(\.id)).count == candidates.count)
        #expect(candidates.contains { $0.id.hasSuffix("departure") })
        #expect(candidates.contains { $0.id.hasSuffix("overdue-120m") })
        #expect(candidates.allSatisfy { $0.fireDate > now })
    }

    @Test
    func privateNotificationBodyDoesNotExposeItemNames() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let input = NotificationScheduleInput(
            activityID: UUID(),
            activityTitle: "家庭旅行",
            departureAt: now.addingTimeInterval(100 * 60 * 60),
            remindersEnabled: true,
            hidesItemNames: true,
            unpreparedCount: 1,
            unloadedCount: 1,
            unresolvedImportantCount: 1,
            unresolvedImportantNames: ["處方藥"]
        )

        let candidates = ReminderScheduleBuilder.build(input: input, now: now)

        #expect(!candidates.contains { $0.body.contains("處方藥") })
        #expect(candidates.contains { $0.body.contains("1 件重要物品") })
    }

    @Test
    func disabledActivityHasNoPendingCandidates() {
        let input = NotificationScheduleInput(
            activityID: UUID(),
            activityTitle: "已關閉提醒",
            departureAt: Date().addingTimeInterval(86_400),
            remindersEnabled: false,
            hidesItemNames: false,
            unpreparedCount: 3,
            unloadedCount: 3,
            unresolvedImportantCount: 1,
            unresolvedImportantNames: ["護照"]
        )

        #expect(ReminderScheduleBuilder.build(input: input).isEmpty)
    }
}
