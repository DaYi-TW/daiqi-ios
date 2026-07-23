@preconcurrency import CloudKit
import Foundation

enum CloudKitSchema {
    enum RecordType {
        static let activity = "Activity"
        static let packingItem = "PackingItem"
        static let operationEvent = "OperationEvent"
        static let activityMember = "ActivityMember"
        static let managedProfile = "ManagedProfile"
        static let packingTemplate = "PackingTemplate"
        static let templateItem = "TemplateItem"
    }

    enum ActivityField {
        static let title = "title"
        static let kind = "kind"
        static let destination = "destination"
        static let departureAt = "departureAt"
        static let createdAt = "createdAt"
        static let updatedAt = "updatedAt"
        static let returnAt = "returnAt"
        static let transportation = "transportation"
        static let status = "status"
        static let ownerUserID = "ownerUserID"
        static let remindersEnabled = "remindersEnabled"
    }

    enum PackingItemField {
        static let activityID = "activityID"
        static let name = "name"
        static let category = "category"
        static let quantity = "quantity"
        static let unit = "unit"
        static let isImportant = "isImportant"
        static let needsPeerVerification = "needsPeerVerification"
        static let updatedAt = "updatedAt"
        static let status = "status"
        static let ownerMemberID = "ownerMemberID"
        static let verifierMemberID = "verifierMemberID"
        static let storageLocation = "storageLocation"
        static let reason = "reason"
        static let problemNote = "problemNote"
        static let source = "source"
        static let sortIndex = "sortIndex"
    }

    enum OperationEventField {
        static let activityID = "activityID"
        static let itemID = "itemID"
        static let action = "action"
        static let actorID = "actorID"
        static let occurredAt = "occurredAt"
        static let clientSequence = "clientSequence"
        static let note = "note"
    }

    enum ActivityMemberField {
        static let activityID = "activityID"
        static let userID = "userID"
        static let displayName = "displayName"
        static let role = "role"
        static let invitationStatus = "invitationStatus"
        static let joinedAt = "joinedAt"
        static let updatedAt = "updatedAt"
    }

    enum ManagedProfileField {
        static let activityID = "activityID"
        static let name = "name"
        static let kind = "kind"
        static let managerMemberID = "managerMemberID"
        static let note = "note"
        static let createdAt = "createdAt"
    }

    enum PackingTemplateField {
        static let name = "name"
        static let kind = "kind"
        static let scope = "scope"
        static let ownerUserID = "ownerUserID"
        static let sourceActivityID = "sourceActivityID"
        static let createdAt = "createdAt"
        static let updatedAt = "updatedAt"
    }

    enum TemplateItemField {
        static let templateID = "templateID"
        static let name = "name"
        static let category = "category"
        static let quantity = "quantity"
        static let unit = "unit"
        static let importance = "importance"
        static let needsPeerVerification = "needsPeerVerification"
        static let sortIndex = "sortIndex"
    }

    struct ActivityDraft: Sendable {
        let id: UUID
        let title: String
        let kind: TripKind
        let destination: String
        let departureAt: Date
        let createdAt: Date
        let updatedAt: Date
        let returnAt: Date?
        let transportation: String
        let status: String
        let ownerUserID: String
        let remindersEnabled: Bool

        init(
            id: UUID = UUID(),
            title: String,
            kind: TripKind,
            destination: String,
            departureAt: Date,
            createdAt: Date = Date(),
            updatedAt: Date = Date(),
            returnAt: Date? = nil,
            transportation: String = "",
            status: String = "preparing",
            ownerUserID: String = "local-user",
            remindersEnabled: Bool = false
        ) {
            self.id = id
            self.title = title
            self.kind = kind
            self.destination = destination
            self.departureAt = departureAt
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.returnAt = returnAt
            self.transportation = transportation
            self.status = status
            self.ownerUserID = ownerUserID
            self.remindersEnabled = remindersEnabled
        }
    }

    struct PackingItemDraft: Sendable {
        let id: UUID
        let name: String
        let category: String
        let quantity: Int
        let unit: String
        let isImportant: Bool
        let needsPeerVerification: Bool
        let status: String
        let ownerMemberID: UUID?
        let verifierMemberID: UUID?
        let storageLocation: String
        let reason: String
        let problemNote: String
        let source: String
        let sortIndex: Int

        init(
            id: UUID = UUID(),
            name: String,
            category: String,
            quantity: Int = 1,
            unit: String = "件",
            isImportant: Bool = false,
            needsPeerVerification: Bool = false,
            status: String = "accepted",
            ownerMemberID: UUID? = nil,
            verifierMemberID: UUID? = nil,
            storageLocation: String = "",
            reason: String = "",
            problemNote: String = "",
            source: String = "manual",
            sortIndex: Int = 0
        ) {
            self.id = id
            self.name = name
            self.category = category
            self.quantity = quantity
            self.unit = unit
            self.isImportant = isImportant
            self.needsPeerVerification = needsPeerVerification
            self.status = status
            self.ownerMemberID = ownerMemberID
            self.verifierMemberID = verifierMemberID
            self.storageLocation = storageLocation
            self.reason = reason
            self.problemNote = problemNote
            self.source = source
            self.sortIndex = sortIndex
        }
    }

    struct OperationEventDraft: Sendable {
        let id: UUID
        let activityID: UUID
        let itemID: UUID?
        let action: String
        let actorID: String
        let occurredAt: Date
        let clientSequence: Int64
        let note: String?

        init(
            id: UUID = UUID(),
            activityID: UUID,
            itemID: UUID?,
            action: String,
            actorID: String,
            occurredAt: Date = Date(),
            clientSequence: Int64,
            note: String? = nil
        ) {
            self.id = id
            self.activityID = activityID
            self.itemID = itemID
            self.action = action
            self.actorID = actorID
            self.occurredAt = occurredAt
            self.clientSequence = clientSequence
            self.note = note
        }
    }

    struct ActivityMemberDraft: Sendable {
        let id: UUID
        let activityID: UUID
        let userID: String?
        let displayName: String
        let role: String
        let invitationStatus: String
        let joinedAt: Date?
        let updatedAt: Date
    }

    struct ManagedProfileDraft: Sendable {
        let id: UUID
        let activityID: UUID
        let name: String
        let kind: String
        let managerMemberID: UUID
        let note: String
        let createdAt: Date
    }

    struct PackingTemplateDraft: Sendable {
        let id: UUID
        let name: String
        let kind: String
        let scope: String
        let ownerUserID: String
        let sourceActivityID: UUID?
        let createdAt: Date
        let updatedAt: Date
    }

    struct TemplateItemDraft: Sendable {
        let id: UUID
        let templateID: UUID
        let name: String
        let category: String
        let quantity: Int
        let unit: String
        let importance: String
        let needsPeerVerification: Bool
        let sortIndex: Int
    }

    static func activityRecord(
        from draft: ActivityDraft,
        zoneID: CKRecordZone.ID
    ) -> CKRecord {
        let recordID = CKRecord.ID(recordName: draft.id.uuidString, zoneID: zoneID)
        let record = CKRecord(recordType: RecordType.activity, recordID: recordID)
        record[ActivityField.title] = draft.title as CKRecordValue
        record[ActivityField.kind] = draft.kind.rawValue as CKRecordValue
        record[ActivityField.destination] = draft.destination as CKRecordValue
        record[ActivityField.departureAt] = draft.departureAt as CKRecordValue
        record[ActivityField.createdAt] = draft.createdAt as CKRecordValue
        record[ActivityField.updatedAt] = draft.updatedAt as CKRecordValue
        if let returnAt = draft.returnAt {
            record[ActivityField.returnAt] = returnAt as CKRecordValue
        }
        record[ActivityField.transportation] = draft.transportation as CKRecordValue
        record[ActivityField.status] = draft.status as CKRecordValue
        record[ActivityField.ownerUserID] = draft.ownerUserID as CKRecordValue
        record[ActivityField.remindersEnabled] = draft.remindersEnabled as CKRecordValue
        return record
    }

    static func packingItemRecord(
        from draft: PackingItemDraft,
        activityRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.packingItem, recordID: recordID)
        record.parent = CKRecord.Reference(record: activityRecord, action: .none)
        record[PackingItemField.activityID] = activityRecord.recordID.recordName as CKRecordValue
        record[PackingItemField.name] = draft.name as CKRecordValue
        record[PackingItemField.category] = draft.category as CKRecordValue
        record[PackingItemField.quantity] = draft.quantity as CKRecordValue
        record[PackingItemField.unit] = draft.unit as CKRecordValue
        record[PackingItemField.isImportant] = draft.isImportant as CKRecordValue
        record[PackingItemField.needsPeerVerification] = draft.needsPeerVerification as CKRecordValue
        record[PackingItemField.updatedAt] = Date() as CKRecordValue
        record[PackingItemField.status] = draft.status as CKRecordValue
        if let ownerMemberID = draft.ownerMemberID {
            record[PackingItemField.ownerMemberID] = ownerMemberID.uuidString as CKRecordValue
        }
        if let verifierMemberID = draft.verifierMemberID {
            record[PackingItemField.verifierMemberID] = verifierMemberID.uuidString as CKRecordValue
        }
        record[PackingItemField.storageLocation] = draft.storageLocation as CKRecordValue
        record[PackingItemField.reason] = draft.reason as CKRecordValue
        record[PackingItemField.problemNote] = draft.problemNote as CKRecordValue
        record[PackingItemField.source] = draft.source as CKRecordValue
        record[PackingItemField.sortIndex] = draft.sortIndex as CKRecordValue
        return record
    }

    static func operationEventRecord(
        from draft: OperationEventDraft,
        activityRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.operationEvent, recordID: recordID)
        record.parent = CKRecord.Reference(record: activityRecord, action: .none)
        record[OperationEventField.activityID] = draft.activityID.uuidString as CKRecordValue
        if let itemID = draft.itemID {
            record[OperationEventField.itemID] = itemID.uuidString as CKRecordValue
        }
        record[OperationEventField.action] = draft.action as CKRecordValue
        record[OperationEventField.actorID] = draft.actorID as CKRecordValue
        record[OperationEventField.occurredAt] = draft.occurredAt as CKRecordValue
        record[OperationEventField.clientSequence] = draft.clientSequence as CKRecordValue
        if let note = draft.note {
            record[OperationEventField.note] = note as CKRecordValue
        }
        return record
    }

    static func activityMemberRecord(
        from draft: ActivityMemberDraft,
        activityRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.activityMember, recordID: recordID)
        record.parent = CKRecord.Reference(record: activityRecord, action: .none)
        record[ActivityMemberField.activityID] = draft.activityID.uuidString as CKRecordValue
        if let userID = draft.userID {
            record[ActivityMemberField.userID] = userID as CKRecordValue
        }
        record[ActivityMemberField.displayName] = draft.displayName as CKRecordValue
        record[ActivityMemberField.role] = draft.role as CKRecordValue
        record[ActivityMemberField.invitationStatus] = draft.invitationStatus as CKRecordValue
        if let joinedAt = draft.joinedAt {
            record[ActivityMemberField.joinedAt] = joinedAt as CKRecordValue
        }
        record[ActivityMemberField.updatedAt] = draft.updatedAt as CKRecordValue
        return record
    }

    static func managedProfileRecord(
        from draft: ManagedProfileDraft,
        activityRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.managedProfile, recordID: recordID)
        record.parent = CKRecord.Reference(record: activityRecord, action: .none)
        record[ManagedProfileField.activityID] = draft.activityID.uuidString as CKRecordValue
        record[ManagedProfileField.name] = draft.name as CKRecordValue
        record[ManagedProfileField.kind] = draft.kind as CKRecordValue
        record[ManagedProfileField.managerMemberID] = draft.managerMemberID.uuidString as CKRecordValue
        record[ManagedProfileField.note] = draft.note as CKRecordValue
        record[ManagedProfileField.createdAt] = draft.createdAt as CKRecordValue
        return record
    }

    static func packingTemplateRecord(
        from draft: PackingTemplateDraft,
        activityRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.packingTemplate, recordID: recordID)
        record.parent = CKRecord.Reference(record: activityRecord, action: .none)
        record[PackingTemplateField.name] = draft.name as CKRecordValue
        record[PackingTemplateField.kind] = draft.kind as CKRecordValue
        record[PackingTemplateField.scope] = draft.scope as CKRecordValue
        record[PackingTemplateField.ownerUserID] = draft.ownerUserID as CKRecordValue
        if let sourceActivityID = draft.sourceActivityID {
            record[PackingTemplateField.sourceActivityID] = sourceActivityID.uuidString as CKRecordValue
        }
        record[PackingTemplateField.createdAt] = draft.createdAt as CKRecordValue
        record[PackingTemplateField.updatedAt] = draft.updatedAt as CKRecordValue
        return record
    }

    static func templateItemRecord(
        from draft: TemplateItemDraft,
        templateRecord: CKRecord
    ) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: draft.id.uuidString,
            zoneID: templateRecord.recordID.zoneID
        )
        let record = CKRecord(recordType: RecordType.templateItem, recordID: recordID)
        record.parent = CKRecord.Reference(record: templateRecord, action: .none)
        record[TemplateItemField.templateID] = draft.templateID.uuidString as CKRecordValue
        record[TemplateItemField.name] = draft.name as CKRecordValue
        record[TemplateItemField.category] = draft.category as CKRecordValue
        record[TemplateItemField.quantity] = draft.quantity as CKRecordValue
        record[TemplateItemField.unit] = draft.unit as CKRecordValue
        record[TemplateItemField.importance] = draft.importance as CKRecordValue
        record[TemplateItemField.needsPeerVerification] = draft.needsPeerVerification as CKRecordValue
        record[TemplateItemField.sortIndex] = draft.sortIndex as CKRecordValue
        return record
    }
}
