import Foundation
import SwiftData

@Model
final class PackingItem {
    var id: UUID
    var activityID: UUID
    var name: String
    var category: String
    var quantity: Int
    var unit: String
    var importanceRaw: String
    var statusRaw: String
    var requiresPeerVerification: Bool
    var ownerMemberID: UUID?
    var verifierMemberID: UUID?
    var storageLocation: String
    var reason: String
    var problemNote: String = ""
    var departureResolutionRaw: String?
    var departureResolutionNote: String = ""
    var sourceRaw: String
    var sortIndex: Int
    var preparedAt: Date?
    var loadedAt: Date?
    var verifiedAt: Date?
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        activityID: UUID,
        name: String,
        category: String,
        quantity: Int = 1,
        unit: String = "件",
        importance: ItemImportance = .normal,
        status: PackingItemStatus = .accepted,
        requiresPeerVerification: Bool = false,
        ownerMemberID: UUID? = nil,
        verifierMemberID: UUID? = nil,
        storageLocation: String = "",
        reason: String = "自行新增",
        problemNote: String = "",
        departureResolution: DepartureResolution? = nil,
        departureResolutionNote: String = "",
        source: ItemSource = .manual,
        sortIndex: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.activityID = activityID
        self.name = name
        self.category = category
        self.quantity = max(quantity, 1)
        self.unit = unit
        self.importanceRaw = importance.rawValue
        self.statusRaw = status.rawValue
        self.requiresPeerVerification = requiresPeerVerification
        self.ownerMemberID = ownerMemberID
        self.verifierMemberID = verifierMemberID
        self.storageLocation = storageLocation
        self.reason = reason
        self.problemNote = problemNote
        self.departureResolutionRaw = departureResolution?.rawValue
        self.departureResolutionNote = departureResolutionNote
        self.sourceRaw = source.rawValue
        self.sortIndex = sortIndex
        self.updatedAt = updatedAt
    }

    var importance: ItemImportance {
        get { ItemImportance(rawValue: importanceRaw) ?? .normal }
        set { importanceRaw = newValue.rawValue }
    }

    var status: PackingItemStatus {
        get { PackingItemStatus(rawValue: statusRaw) ?? .accepted }
        set { statusRaw = newValue.rawValue }
    }

    var departureResolution: DepartureResolution? {
        get { departureResolutionRaw.flatMap(DepartureResolution.init(rawValue:)) }
        set { departureResolutionRaw = newValue?.rawValue }
    }
}
