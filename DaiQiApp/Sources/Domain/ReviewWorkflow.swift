import Foundation

struct PostTripReviewEntryDraft: Identifiable, Sendable, Equatable {
    let id: UUID
    let itemID: UUID?
    let itemName: String
    let kind: ReviewEntryKind
    let quantityAssessment: QuantityAssessment?
    let note: String

    init(
        id: UUID = UUID(),
        itemID: UUID? = nil,
        itemName: String,
        kind: ReviewEntryKind,
        quantityAssessment: QuantityAssessment? = nil,
        note: String = ""
    ) {
        self.id = id
        self.itemID = itemID
        self.itemName = itemName
        self.kind = kind
        self.quantityAssessment = quantityAssessment
        self.note = note
    }
}

struct ReviewSaveResult: Sendable, Equatable {
    let reviewID: UUID
    let entryCount: Int
    let proposedChangeCount: Int
}

struct TemplateChangeDecision: Sendable, Equatable {
    let changeID: UUID
    let isAccepted: Bool
    let scope: TemplateScope
}

struct TemplateFinalizeResult: Sendable, Equatable {
    let templateID: UUID?
    let acceptedCount: Int
    let reviewedCount: Int
}

extension ReviewEntryKind {
    var title: String {
        switch self {
        case .forgotten: "忘記攜帶"
        case .purchasedDuringTrip: "途中臨時購買"
        case .unused: "完全未使用"
        case .quantityAssessment: "數量回顧"
        }
    }
}

extension QuantityAssessment {
    var title: String {
        switch self {
        case .insufficient: "數量不足"
        case .right: "剛剛好"
        case .tooMuch: "數量過多"
        }
    }
}

extension TemplateChangeType {
    var title: String {
        switch self {
        case .addItem: "加入下次範本"
        case .removeItem: "從下次範本移除"
        case .changeQuantity: "調整下次數量"
        case .changeImportance: "設為重要物品"
        case .changeVerificationRule: "調整複核規則"
        }
    }
}
