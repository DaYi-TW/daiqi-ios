import Foundation
import SwiftData
import Testing
@testable import DaiQi

@MainActor
struct PostTripRepositoryTests {
    @Test
    func reviewCreatesPendingChangesWithoutAutomaticallyEditingTemplates() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let activities = LocalActivityRepository(context: context)
        let reviews = PostTripRepository(context: context)
        let activity = try activities.createActivity(
            title: "雨天露營",
            kind: .camping,
            destination: "山區營地",
            departureAt: Date(),
            transportation: "自駕"
        )
        let raincoat = try activities.addItem(
            to: activity,
            name: "雨衣",
            category: "雨具",
            quantity: 1,
            unit: "件",
            importance: .normal,
            requiresPeerVerification: false
        )
        let lantern = try activities.addItem(
            to: activity,
            name: "營燈",
            category: "照明",
            quantity: 2,
            unit: "盞",
            importance: .normal,
            requiresPeerVerification: false
        )

        let result = try reviews.saveReview(
            for: activity,
            entries: [
                PostTripReviewEntryDraft(itemID: raincoat.id, itemName: raincoat.name, kind: .forgotten),
                PostTripReviewEntryDraft(itemID: lantern.id, itemName: lantern.name, kind: .unused),
                PostTripReviewEntryDraft(itemName: "防曬乳", kind: .purchasedDuringTrip)
            ],
            actorID: "local-user"
        )

        #expect(activity.status == .completed)
        #expect(result.entryCount == 3)
        #expect(result.proposedChangeCount == 3)
        let templatesBeforeReview = try context.fetch(FetchDescriptor<PackingTemplate>())
        #expect(templatesBeforeReview.isEmpty)

        let reviewID = result.reviewID
        let changes = try context.fetch(FetchDescriptor<TemplateChange>(
            predicate: #Predicate { $0.reviewID == reviewID }
        ))
        #expect(changes.allSatisfy { !$0.isAccepted && $0.decidedAt == nil })
    }

    @Test
    func acceptedChangesCreateReusableTemplateAndRejectedChangesStayOut() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let activities = LocalActivityRepository(context: context)
        let reviews = PostTripRepository(context: context)
        let activity = try activities.createActivity(
            title: "家庭旅行",
            kind: .travel,
            destination: "高雄",
            departureAt: Date(),
            transportation: "高鐵"
        )
        let umbrella = try activities.addItem(
            to: activity,
            name: "雨傘",
            category: "雨具",
            quantity: 1,
            unit: "把",
            importance: .normal,
            requiresPeerVerification: false
        )
        let result = try reviews.saveReview(
            for: activity,
            entries: [
                PostTripReviewEntryDraft(itemID: umbrella.id, itemName: umbrella.name, kind: .forgotten),
                PostTripReviewEntryDraft(itemName: "暈車藥", kind: .purchasedDuringTrip)
            ],
            actorID: "local-user"
        )
        let reviewID = result.reviewID
        let changes = try context.fetch(FetchDescriptor<TemplateChange>(
            predicate: #Predicate { $0.reviewID == reviewID }
        ))
        let decisions = changes.map {
            TemplateChangeDecision(
                changeID: $0.id,
                isAccepted: $0.itemName == "暈車藥",
                scope: .personal
            )
        }

        let finalized = try reviews.finalizeTemplateChanges(
            for: activity,
            reviewID: reviewID,
            decisions: decisions,
            actorID: "local-user"
        )

        #expect(finalized.acceptedCount == 1)
        let templates = try context.fetch(FetchDescriptor<PackingTemplate>())
        #expect(templates.count == 1)
        let templateID = templates[0].id
        let templateItems = try context.fetch(FetchDescriptor<TemplateItem>(
            predicate: #Predicate { $0.templateID == templateID }
        ))
        #expect(templateItems.contains { $0.name == "暈車藥" })
        #expect(templateItems.first(where: { $0.name == "雨傘" })?.importance == .normal)
        #expect(changes.allSatisfy { $0.decidedAt != nil })
    }
}
