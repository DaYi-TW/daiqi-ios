import Foundation
import SwiftData

@Model
final class PostTripReview {
    var id: UUID
    var activityID: UUID
    var authorUserID: String
    var createdAt: Date
    var savedAt: Date?

    init(
        id: UUID = UUID(),
        activityID: UUID,
        authorUserID: String,
        createdAt: Date = Date(),
        savedAt: Date? = nil
    ) {
        self.id = id
        self.activityID = activityID
        self.authorUserID = authorUserID
        self.createdAt = createdAt
        self.savedAt = savedAt
    }
}

@Model
final class ReviewEntry {
    var id: UUID
    var reviewID: UUID
    var itemName: String
    var kindRaw: String
    var quantityAssessmentRaw: String?
    var note: String

    init(
        id: UUID = UUID(),
        reviewID: UUID,
        itemName: String,
        kind: ReviewEntryKind,
        quantityAssessment: QuantityAssessment? = nil,
        note: String = ""
    ) {
        self.id = id
        self.reviewID = reviewID
        self.itemName = itemName
        self.kindRaw = kind.rawValue
        self.quantityAssessmentRaw = quantityAssessment?.rawValue
        self.note = note
    }

    var kind: ReviewEntryKind {
        get { ReviewEntryKind(rawValue: kindRaw) ?? .forgotten }
        set { kindRaw = newValue.rawValue }
    }

    var quantityAssessment: QuantityAssessment? {
        get { quantityAssessmentRaw.flatMap(QuantityAssessment.init(rawValue:)) }
        set { quantityAssessmentRaw = newValue?.rawValue }
    }
}

@Model
final class TemplateChange {
    var id: UUID
    var reviewID: UUID
    var itemName: String
    var changeTypeRaw: String
    var fromValue: String?
    var toValue: String
    var reason: String
    var isAccepted: Bool
    var scopeRaw: String
    var decidedAt: Date?

    init(
        id: UUID = UUID(),
        reviewID: UUID,
        itemName: String,
        changeType: TemplateChangeType,
        fromValue: String? = nil,
        toValue: String,
        reason: String,
        isAccepted: Bool = false,
        scope: TemplateScope = .personal,
        decidedAt: Date? = nil
    ) {
        self.id = id
        self.reviewID = reviewID
        self.itemName = itemName
        self.changeTypeRaw = changeType.rawValue
        self.fromValue = fromValue
        self.toValue = toValue
        self.reason = reason
        self.isAccepted = isAccepted
        self.scopeRaw = scope.rawValue
        self.decidedAt = decidedAt
    }

    var changeType: TemplateChangeType {
        get { TemplateChangeType(rawValue: changeTypeRaw) ?? .addItem }
        set { changeTypeRaw = newValue.rawValue }
    }

    var scope: TemplateScope {
        get { TemplateScope(rawValue: scopeRaw) ?? .personal }
        set { scopeRaw = newValue.rawValue }
    }
}

@Model
final class PackingTemplate {
    var id: UUID
    var name: String
    var kindRaw: String
    var scopeRaw: String
    var ownerUserID: String
    var sourceActivityID: UUID?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        kind: TripActivityKind,
        scope: TemplateScope,
        ownerUserID: String,
        sourceActivityID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kindRaw = kind.rawValue
        self.scopeRaw = scope.rawValue
        self.ownerUserID = ownerUserID
        self.sourceActivityID = sourceActivityID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var kind: TripActivityKind {
        get { TripActivityKind(rawValue: kindRaw) ?? .camping }
        set { kindRaw = newValue.rawValue }
    }

    var scope: TemplateScope {
        get { TemplateScope(rawValue: scopeRaw) ?? .personal }
        set { scopeRaw = newValue.rawValue }
    }
}

@Model
final class TemplateItem {
    var id: UUID
    var templateID: UUID
    var name: String
    var category: String
    var quantity: Int
    var unit: String
    var importanceRaw: String
    var requiresPeerVerification: Bool
    var sortIndex: Int

    init(
        id: UUID = UUID(),
        templateID: UUID,
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        importance: ItemImportance,
        requiresPeerVerification: Bool,
        sortIndex: Int
    ) {
        self.id = id
        self.templateID = templateID
        self.name = name
        self.category = category
        self.quantity = max(quantity, 1)
        self.unit = unit
        self.importanceRaw = importance.rawValue
        self.requiresPeerVerification = requiresPeerVerification
        self.sortIndex = sortIndex
    }

    var importance: ItemImportance {
        get { ItemImportance(rawValue: importanceRaw) ?? .normal }
        set { importanceRaw = newValue.rawValue }
    }
}
