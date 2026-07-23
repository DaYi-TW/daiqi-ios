import Foundation
import SwiftData

@Model
final class OperationEvent {
    var id: UUID
    var activityID: UUID
    var itemID: UUID?
    var actionRaw: String
    var actorID: String
    var occurredAt: Date
    var clientSequence: Int64
    var note: String?
    var syncStateRaw: String

    init(
        id: UUID = UUID(),
        activityID: UUID,
        itemID: UUID? = nil,
        action: OperationAction,
        actorID: String,
        occurredAt: Date = Date(),
        clientSequence: Int64,
        note: String? = nil,
        syncState: LocalSyncState = .pendingUpload
    ) {
        self.id = id
        self.activityID = activityID
        self.itemID = itemID
        self.actionRaw = action.rawValue
        self.actorID = actorID
        self.occurredAt = occurredAt
        self.clientSequence = clientSequence
        self.note = note
        self.syncStateRaw = syncState.rawValue
    }
}

