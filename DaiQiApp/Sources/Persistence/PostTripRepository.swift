import Foundation
import SwiftData

@MainActor
final class PostTripRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func saveReview(
        for activity: TripActivity,
        entries drafts: [PostTripReviewEntryDraft],
        actorID: String
    ) throws -> ReviewSaveResult {
        let activityID = activity.id
        let existingReview = try context.fetch(FetchDescriptor<PostTripReview>(
            predicate: #Predicate { $0.activityID == activityID }
        )).first
        let review = existingReview ?? PostTripReview(
            activityID: activity.id,
            authorUserID: actorID
        )
        if existingReview == nil { context.insert(review) }

        try deleteChildren(reviewID: review.id)
        let activityItems = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        var proposedKeys = Set<String>()
        var proposedCount = 0

        for draft in drafts {
            let name = draft.itemName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            context.insert(ReviewEntry(
                reviewID: review.id,
                itemName: name,
                kind: draft.kind,
                quantityAssessment: draft.quantityAssessment,
                note: draft.note
            ))

            guard let change = proposedChange(
                for: draft,
                item: activityItems.first(where: { $0.id == draft.itemID })
                    ?? activityItems.first(where: { normalized($0.name) == normalized(name) }),
                reviewID: review.id
            ) else { continue }
            let key = "\(normalized(change.itemName))|\(change.changeTypeRaw)"
            if proposedKeys.insert(key).inserted {
                context.insert(change)
                proposedCount += 1
            }
        }

        review.savedAt = Date()
        activity.status = .completed
        activity.updatedAt = Date()
        context.insert(event(
            activityID: activity.id,
            action: .reviewSaved,
            actorID: actorID,
            note: "旅後回顧 \(drafts.count) 項，提出範本調整 \(proposedCount) 項"
        ))
        try context.save()

        return ReviewSaveResult(
            reviewID: review.id,
            entryCount: drafts.count,
            proposedChangeCount: proposedCount
        )
    }

    func finalizeTemplateChanges(
        for activity: TripActivity,
        reviewID: UUID,
        decisions: [TemplateChangeDecision],
        actorID: String
    ) throws -> TemplateFinalizeResult {
        let changes = try context.fetch(FetchDescriptor<TemplateChange>(
            predicate: #Predicate { $0.reviewID == reviewID }
        ))
        let decisionsByID = Dictionary(uniqueKeysWithValues: decisions.map { ($0.changeID, $0) })
        let acceptedChanges = changes.filter { decisionsByID[$0.id]?.isAccepted == true }

        for change in changes {
            let decision = decisionsByID[change.id]
            change.isAccepted = decision?.isAccepted ?? false
            change.scope = decision?.scope ?? .personal
            change.decidedAt = Date()
        }

        guard let scope = acceptedChanges.first.flatMap({ decisionsByID[$0.id]?.scope }) else {
            try context.save()
            return TemplateFinalizeResult(
                templateID: nil,
                acceptedCount: 0,
                reviewedCount: changes.count
            )
        }

        let activityID = activity.id
        let scopeRaw = scope.rawValue
        var template = try context.fetch(FetchDescriptor<PackingTemplate>(
            predicate: #Predicate {
                $0.sourceActivityID == activityID && $0.scopeRaw == scopeRaw
            }
        )).first
        if template == nil {
            let created = PackingTemplate(
                name: "\(activity.title) 改良範本",
                kind: activity.kind,
                scope: scope,
                ownerUserID: actorID,
                sourceActivityID: activity.id
            )
            context.insert(created)
            template = created
            try seedTemplate(created, from: activity)
        }

        guard let template else {
            throw PostTripRepositoryError.cannotCreateTemplate
        }
        for change in acceptedChanges {
            try apply(change: change, to: template)
        }
        template.scope = scope
        template.updatedAt = Date()
        context.insert(event(
            activityID: activity.id,
            action: .templateChangeAccepted,
            actorID: actorID,
            note: "採納 \(acceptedChanges.count) 項旅後範本調整"
        ))
        try context.save()

        return TemplateFinalizeResult(
            templateID: template.id,
            acceptedCount: acceptedChanges.count,
            reviewedCount: changes.count
        )
    }

    private func proposedChange(
        for draft: PostTripReviewEntryDraft,
        item: PackingItem?,
        reviewID: UUID
    ) -> TemplateChange? {
        switch draft.kind {
        case .forgotten, .purchasedDuringTrip:
            if let item, item.importance != .important {
                return TemplateChange(
                    reviewID: reviewID,
                    itemName: draft.itemName,
                    changeType: .changeImportance,
                    fromValue: item.importanceRaw,
                    toValue: ItemImportance.important.rawValue,
                    reason: draft.kind == .forgotten
                        ? "這次曾忘記攜帶，建議下次提高醒目程度。"
                        : "這次途中臨時購買，建議下次提前準備。"
                )
            }
            if item == nil {
                return TemplateChange(
                    reviewID: reviewID,
                    itemName: draft.itemName,
                    changeType: .addItem,
                    toValue: "1",
                    reason: draft.kind == .forgotten
                        ? "這次忘記攜帶的新項目。"
                        : "這次途中臨時購買的新項目。"
                )
            }
            return nil

        case .unused:
            return TemplateChange(
                reviewID: reviewID,
                itemName: draft.itemName,
                changeType: .removeItem,
                fromValue: item.map { "\($0.quantity)" },
                toValue: "移除",
                reason: "這次完全未使用；是否移除仍由你決定。"
            )

        case .quantityAssessment:
            guard let item, let assessment = draft.quantityAssessment, assessment != .right else {
                return nil
            }
            let nextQuantity = assessment == .insufficient
                ? item.quantity + 1
                : max(item.quantity - 1, 1)
            return TemplateChange(
                reviewID: reviewID,
                itemName: draft.itemName,
                changeType: .changeQuantity,
                fromValue: "\(item.quantity)",
                toValue: "\(nextQuantity)",
                reason: assessment == .insufficient ? "這次數量不足。" : "這次攜帶過多。"
            )
        }
    }

    private func seedTemplate(_ template: PackingTemplate, from activity: TripActivity) throws {
        let activityID = activity.id
        let items = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        for item in items {
            context.insert(TemplateItem(
                templateID: template.id,
                name: item.name,
                category: item.category,
                quantity: item.quantity,
                unit: item.unit,
                importance: item.importance,
                requiresPeerVerification: item.requiresPeerVerification,
                sortIndex: item.sortIndex
            ))
        }
    }

    private func apply(change: TemplateChange, to template: PackingTemplate) throws {
        let templateID = template.id
        let items = try context.fetch(FetchDescriptor<TemplateItem>(
            predicate: #Predicate { $0.templateID == templateID }
        ))
        let existing = items.first { normalized($0.name) == normalized(change.itemName) }

        switch change.changeType {
        case .addItem:
            guard existing == nil else { return }
            context.insert(TemplateItem(
                templateID: template.id,
                name: change.itemName,
                category: "旅後建議",
                quantity: Int(change.toValue) ?? 1,
                unit: "件",
                importance: .normal,
                requiresPeerVerification: false,
                sortIndex: (items.map(\.sortIndex).max() ?? -1) + 1
            ))
        case .removeItem:
            if let existing { context.delete(existing) }
        case .changeQuantity:
            existing?.quantity = max(Int(change.toValue) ?? existing?.quantity ?? 1, 1)
        case .changeImportance:
            existing?.importance = ItemImportance(rawValue: change.toValue) ?? .important
        case .changeVerificationRule:
            existing?.requiresPeerVerification = change.toValue == "true"
        }
    }

    private func deleteChildren(reviewID: UUID) throws {
        let entries = try context.fetch(FetchDescriptor<ReviewEntry>(
            predicate: #Predicate { $0.reviewID == reviewID }
        ))
        entries.forEach { context.delete($0) }
        let changes = try context.fetch(FetchDescriptor<TemplateChange>(
            predicate: #Predicate { $0.reviewID == reviewID }
        ))
        changes.forEach { context.delete($0) }
    }

    private func event(
        activityID: UUID,
        action: OperationAction,
        actorID: String,
        note: String
    ) -> OperationEvent {
        OperationEvent(
            activityID: activityID,
            action: action,
            actorID: actorID,
            clientSequence: Int64(Date().timeIntervalSince1970 * 1_000),
            note: note
        )
    }

    private func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
}

private enum PostTripRepositoryError: LocalizedError {
    case cannotCreateTemplate

    var errorDescription: String? {
        "無法建立旅後範本，請保留回顧資料後再試一次。"
    }
}
