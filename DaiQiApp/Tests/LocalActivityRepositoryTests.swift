import Foundation
import SwiftData
import Testing
@testable import DaiQi

@MainActor
struct LocalActivityRepositoryTests {
    @Test
    func creatingActivityAlsoCreatesLeaderAndOperationEvent() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)

        let activity = try repository.createActivity(
            title: "阿里山三天兩夜",
            kind: .camping,
            destination: "阿里山",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "自駕"
        )

        let activityID = activity.id
        let members = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let events = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.activityID == activityID }
        ))

        #expect(members.count == 1)
        #expect(members.first?.roleRaw == MemberRole.leader.rawValue)
        #expect(events.contains { $0.actionRaw == OperationAction.created.rawValue })
    }

    @Test
    func preparedStateCreatesAppendOnlyEvent() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "日月潭兩天一夜",
            kind: .camping,
            destination: "日月潭",
            departureAt: Date(),
            transportation: "自駕"
        )
        let item = try repository.addItem(
            to: activity,
            name: "帳篷本體",
            category: "住宿與搭設",
            quantity: 1,
            unit: "頂",
            importance: .important,
            requiresPeerVerification: true
        )

        try repository.markPrepared(item, actorID: "local-user")

        let itemID = item.id
        let events = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.itemID == itemID }
        ))
        #expect(item.status == .prepared)
        #expect(events.contains { $0.actionRaw == OperationAction.prepared.rawValue })
    }

    @Test
    func loadingImportantItemQueuesPeerVerificationAndRejectsSelfVerification() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "親子露營",
            kind: .camping,
            destination: "山區營地",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "自駕"
        )
        let item = try repository.addItem(
            to: activity,
            name: "急救包",
            category: "安全",
            quantity: 1,
            unit: "組",
            importance: .important,
            requiresPeerVerification: true
        )

        try repository.markPrepared(item, actorID: "local-user")
        try repository.markLoaded(item, actorID: "local-user")

        #expect(item.status == .waitingForVerification)
        #expect(item.loadedAt != nil)

        var rejectedSelfVerification = false
        do {
            try repository.peerVerify(
                item,
                verifierMemberID: item.ownerMemberID!,
                actorID: "local-user"
            )
        } catch PackingWorkflowError.ownerCannotSelfVerify {
            rejectedSelfVerification = true
        }
        #expect(rejectedSelfVerification)

        try repository.peerVerify(
            item,
            verifierMemberID: UUID(),
            actorID: "peer-user"
        )
        #expect(item.status == .verified)
        #expect(item.verifiedAt != nil)
    }

    @Test
    func departureRequiresResolutionAndStopsRemindersAfterConfirmation() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "海外旅行",
            kind: .travel,
            destination: "東京",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "飛機"
        )
        activity.remindersEnabled = true
        let item = try repository.addItem(
            to: activity,
            name: "護照",
            category: "證件",
            quantity: 1,
            unit: "本",
            importance: .important,
            requiresPeerVerification: true
        )

        var blockedDeparture = false
        do {
            try repository.confirmDeparture(activity, actorID: "local-user")
        } catch PackingWorkflowError.unresolvedImportantItems(_) {
            blockedDeparture = true
        }
        #expect(blockedDeparture)

        try repository.resolveAtDeparture(
            item,
            resolution: .notBringing,
            note: "證件過期，取消此段行程",
            actorID: "local-user"
        )
        try repository.confirmDeparture(activity, actorID: "local-user")

        #expect(item.status == .waivedAtDeparture)
        #expect(activity.status == .departed)
        #expect(activity.remindersEnabled == false)

        let activityID = activity.id
        let events = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        #expect(events.contains { $0.actionRaw == OperationAction.waivedAtDeparture.rawValue })
        #expect(events.contains { $0.actionRaw == OperationAction.departed.rawValue })
    }

    @Test
    func itemCanBeEditedReorderedAndDeletedWithEvents() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "清單調整測試",
            kind: .camping,
            destination: "營地",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "自駕"
        )
        let first = try repository.addItem(
            to: activity,
            name: "睡袋",
            category: "寢具",
            quantity: 1,
            unit: "個",
            importance: .normal,
            requiresPeerVerification: false
        )
        let second = try repository.addItem(
            to: activity,
            name: "營燈",
            category: "照明",
            quantity: 1,
            unit: "盞",
            importance: .normal,
            requiresPeerVerification: false
        )

        try repository.updateItem(
            first,
            name: "冬季睡袋",
            category: "寢具",
            quantity: 2,
            unit: "個",
            storageLocation: "後車廂",
            importance: .important,
            requiresPeerVerification: true,
            actorID: "local-user"
        )
        try repository.reorderItems(
            activityID: activity.id,
            orderedItems: [second, first],
            actorID: "local-user"
        )
        try repository.deleteItem(second, actorID: "local-user")

        #expect(first.name == "冬季睡袋")
        #expect(first.quantity == 2)
        #expect(first.storageLocation == "後車廂")
        #expect(first.sortIndex == 1)

        let activityID = activity.id
        let remaining = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let events = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        #expect(remaining.count == 1)
        #expect(events.contains { $0.actionRaw == OperationAction.itemEdited.rawValue })
        #expect(events.contains { $0.actionRaw == OperationAction.itemsReordered.rawValue })
        #expect(events.contains { $0.actionRaw == OperationAction.itemDeleted.rawValue })
    }
}
