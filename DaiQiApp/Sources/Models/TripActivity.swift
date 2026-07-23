import Foundation
import SwiftData

@Model
final class TripActivity {
    var id: UUID
    var title: String
    var kindRaw: String
    var destination: String
    var departureAt: Date
    var returnAt: Date?
    var transportation: String
    var statusRaw: String
    var ownerUserID: String
    var remindersEnabled: Bool = false
    var cloudScopeRaw: String
    var cloudZoneName: String?
    var cloudRootRecordName: String?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        kind: TripActivityKind,
        destination: String,
        departureAt: Date,
        returnAt: Date? = nil,
        transportation: String = "",
        status: TripActivityStatus = .draft,
        ownerUserID: String = "local-user",
        remindersEnabled: Bool = false,
        cloudScope: LocalSyncState = .localOnly,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.kindRaw = kind.rawValue
        self.destination = destination
        self.departureAt = departureAt
        self.returnAt = returnAt
        self.transportation = transportation
        self.statusRaw = status.rawValue
        self.ownerUserID = ownerUserID
        self.remindersEnabled = remindersEnabled
        self.cloudScopeRaw = cloudScope.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var kind: TripActivityKind {
        get { TripActivityKind(rawValue: kindRaw) ?? .camping }
        set { kindRaw = newValue.rawValue }
    }

    var status: TripActivityStatus {
        get { TripActivityStatus(rawValue: statusRaw) ?? .draft }
        set { statusRaw = newValue.rawValue }
    }

    var syncState: LocalSyncState {
        get { LocalSyncState(rawValue: cloudScopeRaw) ?? .localOnly }
        set { cloudScopeRaw = newValue.rawValue }
    }
}
