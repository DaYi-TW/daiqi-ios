import Foundation
import SwiftData
import Testing
@testable import DaiQi

@MainActor
struct MemberAssignmentTests {
    @Test
    func leaderCanVerifyImportantItemAssignedToAnotherMember() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "多人露營",
            kind: .camping,
            destination: "山區營地",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "自駕"
        )
        let member = try repository.addDraftMember(
            to: activity,
            displayName: "小林",
            actorID: "local-user"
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

        try repository.assign(item, to: member, actorID: "local-user")
        try repository.markPrepared(item, actorID: "peer-user")
        try repository.markLoaded(item, actorID: "peer-user")

        let activityID = activity.id
        let leader = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        )).first { $0.role == .leader }!
        try repository.peerVerify(
            item,
            verifierMemberID: leader.id,
            actorID: "local-user"
        )

        #expect(item.ownerMemberID == member.id)
        #expect(item.verifierMemberID == leader.id)
        #expect(item.status == .verified)
    }

    @Test
    func rejectedVerificationBecomesVisibleProblem() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "複核問題",
            kind: .travel,
            destination: "機場",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "飛機"
        )
        let peer = try repository.addDraftMember(to: activity, displayName: "同行者", actorID: "local-user")
        let item = try repository.addItem(
            to: activity,
            name: "護照",
            category: "證件",
            quantity: 2,
            unit: "本",
            importance: .important,
            requiresPeerVerification: true
        )
        try repository.assign(item, to: peer, actorID: "local-user")
        try repository.markPrepared(item, actorID: "peer-user")
        try repository.markLoaded(item, actorID: "peer-user")

        let activityID = activity.id
        let leader = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        )).first { $0.role == .leader }!
        try repository.rejectVerification(
            item,
            verifierMemberID: leader.id,
            note: "只找到一本護照",
            actorID: "local-user"
        )

        #expect(item.status == .problem)
        #expect(item.problemNote == "只找到一本護照")
    }

    @Test
    func removingMemberReopensTheirAssignmentsAndProfilesAreManagedLocally() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "家庭旅行",
            kind: .travel,
            destination: "台東",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "火車"
        )
        let member = try repository.addDraftMember(to: activity, displayName: "家人", actorID: "local-user")
        let item = try repository.addItem(
            to: activity,
            name: "兒童藥品",
            category: "健康",
            quantity: 1,
            unit: "組",
            importance: .important,
            requiresPeerVerification: true
        )
        let profile = try repository.addManagedProfile(
            to: activity,
            name: "小安",
            kind: .child,
            managerMemberID: member.id,
            actorID: "local-user"
        )
        try repository.assign(item, to: member, actorID: "local-user")

        try repository.removeManagedProfile(profile, actorID: "local-user")
        try repository.removeMember(member, actorID: "local-user")

        #expect(item.ownerMemberID == nil)
        #expect(item.status == .accepted)
        #expect(item.problemNote == "成員已移除，等待重新分派")
        let remainingProfiles = try context.fetch(FetchDescriptor<ManagedProfile>())
        #expect(remainingProfiles.isEmpty)
    }
}
