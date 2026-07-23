import Foundation
import SwiftData
import Testing
@testable import DaiQi

@MainActor
struct TemplateApplicationTests {
    @Test
    func builtInCatalogCoversCampingAndTravelSafetyBasics() {
        #expect(BuiltInTemplateCatalog.camping.items.count == 20)
        #expect(BuiltInTemplateCatalog.travel.items.count == 18)
        #expect(BuiltInTemplateCatalog.camping.items.contains {
            $0.name == "急救包" && $0.importance == .important && $0.requiresPeerVerification
        })
        #expect(BuiltInTemplateCatalog.travel.items.contains {
            $0.name == "身分證件或護照" && $0.importance == .important
        })
    }

    @Test
    func applyingTemplateSkipsDuplicatesAndKeepsSourceAndReason() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "範本測試",
            kind: .camping,
            destination: "營地",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "自駕"
        )
        let drafts = Array(BuiltInTemplateCatalog.camping.items.prefix(4))

        let first = try repository.applyTemplate(
            drafts,
            named: "露營基礎範本",
            to: activity,
            actorID: "local-user"
        )
        let second = try repository.applyTemplate(
            drafts,
            named: "露營基礎範本",
            to: activity,
            actorID: "local-user"
        )

        #expect(first.insertedCount == 4)
        #expect(first.duplicateCount == 0)
        #expect(second.insertedCount == 0)
        #expect(second.duplicateCount == 4)

        let activityID = activity.id
        let items = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let events = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        #expect(items.count == 4)
        #expect(items.allSatisfy { $0.sourceRaw == ItemSource.template.rawValue })
        #expect(items.allSatisfy { !$0.reason.isEmpty })
        #expect(events.contains { $0.actionRaw == OperationAction.templateApplied.rawValue })
    }

    @Test
    func acceptedSuggestionPreservesModelProvenance() throws {
        let container = try AppModelContainer.make(inMemory: true)
        let context = container.mainContext
        let repository = LocalActivityRepository(context: context)
        let activity = try repository.createActivity(
            title: "建議測試",
            kind: .travel,
            destination: "東京",
            departureAt: Date().addingTimeInterval(86_400),
            transportation: "飛機"
        )
        let draft = PackingItemDraft(
            name: "交通卡",
            category: "金錢與付款工具",
            unit: "張",
            reason: "目的地大眾運輸常用。",
            source: .appleFoundationModel
        )

        let result = try repository.acceptSuggestions(
            [draft],
            to: activity,
            actorID: "local-user"
        )
        let activityID = activity.id
        let items = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))

        #expect(result.insertedCount == 1)
        #expect(items.first?.sourceRaw == ItemSource.appleFoundationModel.rawValue)
        #expect(items.first?.reason == "目的地大眾運輸常用。")
    }
}
