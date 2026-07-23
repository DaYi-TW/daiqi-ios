import Foundation

enum TripActivityKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case camping
    case travel

    var id: String { rawValue }
    var title: String { self == .camping ? "露營" : "旅遊" }
}

enum TripActivityStatus: String, Codable, CaseIterable, Sendable {
    case draft
    case preparing
    case loading
    case departed
    case completed
    case archived
}

enum ItemImportance: String, Codable, CaseIterable, Sendable {
    case normal
    case important
}

enum PackingItemStatus: String, Codable, CaseIterable, Sendable {
    case suggested
    case accepted
    case preparing
    case prepared
    case preparationReopened
    case loaded
    case waitingForVerification
    case verified
    case problem
    case waivedAtDeparture
}

enum ItemSource: String, Codable, CaseIterable, Sendable {
    case manual
    case template
    case appleFoundationModel
    case curatedFallback
    case history
}

enum MemberRole: String, Codable, CaseIterable, Sendable {
    case leader
    case member
}

enum InvitationStatus: String, Codable, CaseIterable, Sendable {
    case localDraft
    case invited
    case accepted
    case declined
    case removed
}

enum ManagedProfileKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case child
    case pet
    case vehicle
    case familyMember
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .child: "小孩"
        case .pet: "寵物"
        case .vehicle: "車輛"
        case .familyMember: "家人"
        case .custom: "其他"
        }
    }
}

enum OperationAction: String, Codable, CaseIterable, Sendable {
    case created
    case itemEdited
    case itemDeleted
    case itemsReordered
    case templateApplied
    case suggestionAccepted
    case memberAdded
    case memberRemoved
    case managedProfileAdded
    case managedProfileRemoved
    case assigned
    case claimed
    case prepared
    case loaded
    case unloaded
    case peerVerified
    case verificationRejected
    case problemReported
    case problemResolved
    case reassigned
    case reminderSnoozed
    case substituted
    case waivedAtDeparture
    case departureDelayed
    case departed
    case reviewSaved
    case templateChangeAccepted
}

enum DepartureResolution: String, Codable, CaseIterable, Identifiable, Sendable {
    case substituted
    case notBringing
    case departAnyway

    var id: String { rawValue }

    var title: String {
        switch self {
        case .substituted: "使用替代品"
        case .notBringing: "確認不攜帶"
        case .departAnyway: "仍要出發"
        }
    }
}

enum LocalSyncState: String, Codable, CaseIterable, Sendable {
    case localOnly
    case pendingUpload
    case synced
    case conflict
    case failed
}

enum ReviewEntryKind: String, Codable, CaseIterable, Sendable {
    case forgotten
    case purchasedDuringTrip
    case unused
    case quantityAssessment
}

enum QuantityAssessment: String, Codable, CaseIterable, Sendable {
    case insufficient
    case right
    case tooMuch
}

enum TemplateChangeType: String, Codable, CaseIterable, Sendable {
    case addItem
    case removeItem
    case changeQuantity
    case changeImportance
    case changeVerificationRule
}

enum TemplateScope: String, Codable, CaseIterable, Sendable {
    case personal
    case sharedGroup
}

enum SubscriptionTier: String, Codable, CaseIterable, Sendable {
    case free
    case full
}
