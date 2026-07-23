@preconcurrency import CloudKit
import Foundation
import SwiftData

/// CKSyncEngine 的磁碟層：CKRecord system fields、同步 state 與 App domain model
/// 在同一個 SwiftData store 中提交，避免 App 重開後遺失 change token。
actor SwiftDataCloudStore: CloudSyncLocalStoring {
    private let context: ModelContext
    private var lastPersistenceError: String?

    init(container: ModelContainer) {
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    func upsert(_ record: CKRecord) {
        perform {
            try cache(record)
            try mergeDomainRecord(record)
            try context.save()
        }
    }

    func upsert(_ newRecords: [CKRecord]) {
        perform {
            for record in newRecords {
                try cache(record)
                try mergeDomainRecord(record)
            }
            try context.save()
        }
    }

    func delete(_ recordID: CKRecord.ID) {
        perform {
            let key = Self.key(for: recordID)
            if let cached = try context.fetch(FetchDescriptor<CloudRecordCache>(
                predicate: #Predicate { $0.key == key }
            )).first {
                try deleteDomainRecord(recordType: cached.recordType, recordName: cached.recordName)
                context.delete(cached)
                try context.save()
            }
        }
    }

    func record(for recordID: CKRecord.ID) -> CKRecord? {
        var result: CKRecord?
        perform {
            let key = Self.key(for: recordID)
            guard let cache = try context.fetch(FetchDescriptor<CloudRecordCache>(
                predicate: #Predicate { $0.key == key }
            )).first else { return }
            result = try Self.decodeRecord(cache.archiveData)
        }
        return result
    }

    func records(in zoneID: CKRecordZone.ID) -> [CKRecord] {
        var result: [CKRecord] = []
        perform {
            let zoneName = zoneID.zoneName
            let ownerName = zoneID.ownerName
            let caches = try context.fetch(FetchDescriptor<CloudRecordCache>())
                .filter { $0.zoneName == zoneName && $0.ownerName == ownerName }
            result = caches.compactMap { try? Self.decodeRecord($0.archiveData) }
        }
        return result
    }

    func saveSyncState(
        _ serialization: CKSyncEngine.State.Serialization,
        for scope: CKDatabase.Scope
    ) {
        perform {
            let scopeRaw = scope.rawValue
            let data = try JSONEncoder().encode(serialization)
            if let cache = try context.fetch(FetchDescriptor<CloudSyncStateCache>(
                predicate: #Predicate { $0.scopeRaw == scopeRaw }
            )).first {
                cache.serializationData = data
                cache.updatedAt = Date()
            } else {
                context.insert(CloudSyncStateCache(
                    scopeRaw: scopeRaw,
                    serializationData: data
                ))
            }
            try context.save()
        }
    }

    func syncState(for scope: CKDatabase.Scope) -> CKSyncEngine.State.Serialization? {
        var result: CKSyncEngine.State.Serialization?
        perform {
            let scopeRaw = scope.rawValue
            guard let cache = try context.fetch(FetchDescriptor<CloudSyncStateCache>(
                predicate: #Predicate { $0.scopeRaw == scopeRaw }
            )).first else { return }
            result = try JSONDecoder().decode(
                CKSyncEngine.State.Serialization.self,
                from: cache.serializationData
            )
        }
        return result
    }

    func clearSyncState(for scope: CKDatabase.Scope) {
        perform {
            let scopeRaw = scope.rawValue
            let caches = try context.fetch(FetchDescriptor<CloudSyncStateCache>(
                predicate: #Predicate { $0.scopeRaw == scopeRaw }
            ))
            caches.forEach(context.delete)
            try context.save()
        }
    }

    func persistenceError() -> String? {
        lastPersistenceError
    }

    private func perform(_ operation: () throws -> Void) {
        do {
            try operation()
            lastPersistenceError = nil
        } catch {
            context.rollback()
            lastPersistenceError = error.localizedDescription
        }
    }

    private func cache(_ record: CKRecord) throws {
        let key = Self.key(for: record.recordID)
        let data = try NSKeyedArchiver.archivedData(
            withRootObject: record,
            requiringSecureCoding: true
        )
        if let cache = try context.fetch(FetchDescriptor<CloudRecordCache>(
            predicate: #Predicate { $0.key == key }
        )).first {
            cache.recordType = record.recordType
            cache.archiveData = data
            cache.updatedAt = Date()
        } else {
            context.insert(CloudRecordCache(
                key: key,
                recordName: record.recordID.recordName,
                zoneName: record.recordID.zoneID.zoneName,
                ownerName: record.recordID.zoneID.ownerName,
                recordType: record.recordType,
                archiveData: data
            ))
        }
    }

    private func mergeDomainRecord(_ record: CKRecord) throws {
        switch record.recordType {
        case CloudKitSchema.RecordType.activity:
            try mergeActivity(record)
        case CloudKitSchema.RecordType.packingItem:
            try mergePackingItem(record)
        case CloudKitSchema.RecordType.operationEvent:
            try mergeOperationEvent(record)
        case CloudKitSchema.RecordType.activityMember:
            try mergeActivityMember(record)
        case CloudKitSchema.RecordType.managedProfile:
            try mergeManagedProfile(record)
        case CloudKitSchema.RecordType.packingTemplate:
            try mergePackingTemplate(record)
        case CloudKitSchema.RecordType.templateItem:
            try mergeTemplateItem(record)
        default:
            break
        }
    }

    private func mergeActivity(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName) else { return }
        let existing = try context.fetch(FetchDescriptor<TripActivity>(
            predicate: #Predicate { $0.id == id }
        )).first
        let kind = TripActivityKind(rawValue: string(record, CloudKitSchema.ActivityField.kind) ?? "") ?? .travel
        let activity = existing ?? TripActivity(
            id: id,
            title: string(record, CloudKitSchema.ActivityField.title) ?? "未命名活動",
            kind: kind,
            destination: string(record, CloudKitSchema.ActivityField.destination) ?? "",
            departureAt: date(record, CloudKitSchema.ActivityField.departureAt) ?? Date(),
            cloudScope: .synced
        )
        if existing == nil { context.insert(activity) }
        activity.title = string(record, CloudKitSchema.ActivityField.title) ?? activity.title
        activity.kind = kind
        activity.destination = string(record, CloudKitSchema.ActivityField.destination) ?? activity.destination
        activity.departureAt = date(record, CloudKitSchema.ActivityField.departureAt) ?? activity.departureAt
        activity.returnAt = date(record, CloudKitSchema.ActivityField.returnAt)
        activity.transportation = string(record, CloudKitSchema.ActivityField.transportation) ?? ""
        activity.statusRaw = string(record, CloudKitSchema.ActivityField.status) ?? activity.statusRaw
        activity.ownerUserID = string(record, CloudKitSchema.ActivityField.ownerUserID) ?? activity.ownerUserID
        activity.remindersEnabled = bool(record, CloudKitSchema.ActivityField.remindersEnabled) ?? false
        activity.cloudZoneName = record.recordID.zoneID.zoneName
        activity.cloudRootRecordName = record.recordID.recordName
        activity.syncState = .synced
        activity.updatedAt = date(record, CloudKitSchema.ActivityField.updatedAt) ?? Date()
    }

    private func mergePackingItem(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let activityID = string(record, CloudKitSchema.PackingItemField.activityID)
                .flatMap(UUID.init(uuidString:)) else { return }
        let existing = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.id == id }
        )).first
        let item = existing ?? PackingItem(
            id: id,
            activityID: activityID,
            name: string(record, CloudKitSchema.PackingItemField.name) ?? "未命名物品",
            category: string(record, CloudKitSchema.PackingItemField.category) ?? "其他"
        )
        if existing == nil { context.insert(item) }
        item.name = string(record, CloudKitSchema.PackingItemField.name) ?? item.name
        item.category = string(record, CloudKitSchema.PackingItemField.category) ?? item.category
        item.quantity = integer(record, CloudKitSchema.PackingItemField.quantity) ?? item.quantity
        item.unit = string(record, CloudKitSchema.PackingItemField.unit) ?? item.unit
        item.importance = bool(record, CloudKitSchema.PackingItemField.isImportant) == true ? .important : .normal
        item.requiresPeerVerification = bool(record, CloudKitSchema.PackingItemField.needsPeerVerification) ?? false
        item.statusRaw = string(record, CloudKitSchema.PackingItemField.status) ?? item.statusRaw
        item.ownerMemberID = string(record, CloudKitSchema.PackingItemField.ownerMemberID).flatMap(UUID.init(uuidString:))
        item.verifierMemberID = string(record, CloudKitSchema.PackingItemField.verifierMemberID).flatMap(UUID.init(uuidString:))
        item.storageLocation = string(record, CloudKitSchema.PackingItemField.storageLocation) ?? ""
        item.reason = string(record, CloudKitSchema.PackingItemField.reason) ?? "iCloud 同步"
        item.problemNote = string(record, CloudKitSchema.PackingItemField.problemNote) ?? ""
        item.sourceRaw = string(record, CloudKitSchema.PackingItemField.source) ?? ItemSource.manual.rawValue
        item.sortIndex = integer(record, CloudKitSchema.PackingItemField.sortIndex) ?? item.sortIndex
        item.updatedAt = date(record, CloudKitSchema.PackingItemField.updatedAt) ?? Date()
    }

    private func mergeOperationEvent(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let activityID = string(record, CloudKitSchema.OperationEventField.activityID)
                .flatMap(UUID.init(uuidString:)),
              let actionRaw = string(record, CloudKitSchema.OperationEventField.action),
              let action = OperationAction(rawValue: actionRaw) else { return }
        let exists = try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.id == id }
        )).first != nil
        guard !exists else { return }
        context.insert(OperationEvent(
            id: id,
            activityID: activityID,
            itemID: string(record, CloudKitSchema.OperationEventField.itemID).flatMap(UUID.init(uuidString:)),
            action: action,
            actorID: string(record, CloudKitSchema.OperationEventField.actorID) ?? "icloud",
            occurredAt: date(record, CloudKitSchema.OperationEventField.occurredAt) ?? Date(),
            clientSequence: int64(record, CloudKitSchema.OperationEventField.clientSequence) ?? 0,
            note: string(record, CloudKitSchema.OperationEventField.note),
            syncState: .synced
        ))
    }

    private func mergeActivityMember(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let activityID = string(record, CloudKitSchema.ActivityMemberField.activityID)
                .flatMap(UUID.init(uuidString:)) else { return }
        let existing = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.id == id }
        )).first
        let member = existing ?? ActivityMember(
            id: id,
            activityID: activityID,
            displayName: string(record, CloudKitSchema.ActivityMemberField.displayName) ?? "同行成員"
        )
        if existing == nil { context.insert(member) }
        member.userID = string(record, CloudKitSchema.ActivityMemberField.userID)
        member.displayName = string(record, CloudKitSchema.ActivityMemberField.displayName) ?? member.displayName
        member.roleRaw = string(record, CloudKitSchema.ActivityMemberField.role) ?? MemberRole.member.rawValue
        member.invitationStatusRaw = string(
            record,
            CloudKitSchema.ActivityMemberField.invitationStatus
        ) ?? InvitationStatus.invited.rawValue
        member.joinedAt = date(record, CloudKitSchema.ActivityMemberField.joinedAt)
        member.updatedAt = date(record, CloudKitSchema.ActivityMemberField.updatedAt) ?? Date()
    }

    private func mergeManagedProfile(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let activityID = string(record, CloudKitSchema.ManagedProfileField.activityID)
                .flatMap(UUID.init(uuidString:)),
              let managerID = string(record, CloudKitSchema.ManagedProfileField.managerMemberID)
                .flatMap(UUID.init(uuidString:)) else { return }
        let existing = try context.fetch(FetchDescriptor<ManagedProfile>(
            predicate: #Predicate { $0.id == id }
        )).first
        let kind = ManagedProfileKind(
            rawValue: string(record, CloudKitSchema.ManagedProfileField.kind) ?? ""
        ) ?? .custom
        let profile = existing ?? ManagedProfile(
            id: id,
            activityID: activityID,
            name: string(record, CloudKitSchema.ManagedProfileField.name) ?? "代管對象",
            kind: kind,
            managerMemberID: managerID
        )
        if existing == nil { context.insert(profile) }
        profile.name = string(record, CloudKitSchema.ManagedProfileField.name) ?? profile.name
        profile.kind = kind
        profile.managerMemberID = managerID
        profile.note = string(record, CloudKitSchema.ManagedProfileField.note) ?? ""
        profile.createdAt = date(record, CloudKitSchema.ManagedProfileField.createdAt) ?? profile.createdAt
    }

    private func mergePackingTemplate(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName) else { return }
        let existing = try context.fetch(FetchDescriptor<PackingTemplate>(
            predicate: #Predicate { $0.id == id }
        )).first
        let kind = TripActivityKind(
            rawValue: string(record, CloudKitSchema.PackingTemplateField.kind) ?? ""
        ) ?? .travel
        let scope = TemplateScope(
            rawValue: string(record, CloudKitSchema.PackingTemplateField.scope) ?? ""
        ) ?? .sharedGroup
        let template = existing ?? PackingTemplate(
            id: id,
            name: string(record, CloudKitSchema.PackingTemplateField.name) ?? "同行範本",
            kind: kind,
            scope: scope,
            ownerUserID: string(record, CloudKitSchema.PackingTemplateField.ownerUserID) ?? "icloud"
        )
        if existing == nil { context.insert(template) }
        template.name = string(record, CloudKitSchema.PackingTemplateField.name) ?? template.name
        template.kind = kind
        template.scope = scope
        template.ownerUserID = string(
            record,
            CloudKitSchema.PackingTemplateField.ownerUserID
        ) ?? template.ownerUserID
        template.sourceActivityID = string(
            record,
            CloudKitSchema.PackingTemplateField.sourceActivityID
        ).flatMap(UUID.init(uuidString:))
        template.createdAt = date(
            record,
            CloudKitSchema.PackingTemplateField.createdAt
        ) ?? template.createdAt
        template.updatedAt = date(
            record,
            CloudKitSchema.PackingTemplateField.updatedAt
        ) ?? Date()
    }

    private func mergeTemplateItem(_ record: CKRecord) throws {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let templateID = string(record, CloudKitSchema.TemplateItemField.templateID)
                .flatMap(UUID.init(uuidString:)) else { return }
        let existing = try context.fetch(FetchDescriptor<TemplateItem>(
            predicate: #Predicate { $0.id == id }
        )).first
        let importance = ItemImportance(
            rawValue: string(record, CloudKitSchema.TemplateItemField.importance) ?? ""
        ) ?? .normal
        let item = existing ?? TemplateItem(
            id: id,
            templateID: templateID,
            name: string(record, CloudKitSchema.TemplateItemField.name) ?? "未命名物品",
            category: string(record, CloudKitSchema.TemplateItemField.category) ?? "其他",
            quantity: integer(record, CloudKitSchema.TemplateItemField.quantity) ?? 1,
            unit: string(record, CloudKitSchema.TemplateItemField.unit) ?? "件",
            importance: importance,
            requiresPeerVerification: bool(
                record,
                CloudKitSchema.TemplateItemField.needsPeerVerification
            ) ?? false,
            sortIndex: integer(record, CloudKitSchema.TemplateItemField.sortIndex) ?? 0
        )
        if existing == nil { context.insert(item) }
        item.name = string(record, CloudKitSchema.TemplateItemField.name) ?? item.name
        item.category = string(record, CloudKitSchema.TemplateItemField.category) ?? item.category
        item.quantity = integer(record, CloudKitSchema.TemplateItemField.quantity) ?? item.quantity
        item.unit = string(record, CloudKitSchema.TemplateItemField.unit) ?? item.unit
        item.importance = importance
        item.requiresPeerVerification = bool(
            record,
            CloudKitSchema.TemplateItemField.needsPeerVerification
        ) ?? false
        item.sortIndex = integer(record, CloudKitSchema.TemplateItemField.sortIndex) ?? item.sortIndex
    }

    private func deleteDomainRecord(recordType: String, recordName: String) throws {
        guard let id = UUID(uuidString: recordName) else { return }
        switch recordType {
        case CloudKitSchema.RecordType.activity:
            try deleteActivity(id)
        case CloudKitSchema.RecordType.packingItem:
            try context.fetch(FetchDescriptor<PackingItem>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        case CloudKitSchema.RecordType.operationEvent:
            try context.fetch(FetchDescriptor<OperationEvent>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        case CloudKitSchema.RecordType.activityMember:
            try context.fetch(FetchDescriptor<ActivityMember>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        case CloudKitSchema.RecordType.managedProfile:
            try context.fetch(FetchDescriptor<ManagedProfile>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        case CloudKitSchema.RecordType.packingTemplate:
            try context.fetch(FetchDescriptor<TemplateItem>(
                predicate: #Predicate { $0.templateID == id }
            )).forEach(context.delete)
            try context.fetch(FetchDescriptor<PackingTemplate>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        case CloudKitSchema.RecordType.templateItem:
            try context.fetch(FetchDescriptor<TemplateItem>(
                predicate: #Predicate { $0.id == id }
            )).forEach(context.delete)
        default:
            break
        }
    }

    private func deleteActivity(_ id: UUID) throws {
        try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == id }
        )).forEach(context.delete)
        try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == id }
        )).forEach(context.delete)
        try context.fetch(FetchDescriptor<ManagedProfile>(
            predicate: #Predicate { $0.activityID == id }
        )).forEach(context.delete)
        try context.fetch(FetchDescriptor<OperationEvent>(
            predicate: #Predicate { $0.activityID == id }
        )).forEach(context.delete)
        try context.fetch(FetchDescriptor<TripActivity>(
            predicate: #Predicate { $0.id == id }
        )).forEach(context.delete)
    }

    private static func key(for recordID: CKRecord.ID) -> String {
        [recordID.zoneID.ownerName, recordID.zoneID.zoneName, recordID.recordName]
            .joined(separator: "|")
    }

    private static func decodeRecord(_ data: Data) throws -> CKRecord {
        guard let record = try NSKeyedUnarchiver.unarchivedObject(
            ofClass: CKRecord.self,
            from: data
        ) else { throw CloudStoreError.invalidRecordArchive }
        return record
    }

    private func string(_ record: CKRecord, _ key: String) -> String? {
        record[key] as? String
    }

    private func date(_ record: CKRecord, _ key: String) -> Date? {
        record[key] as? Date
    }

    private func bool(_ record: CKRecord, _ key: String) -> Bool? {
        (record[key] as? NSNumber)?.boolValue ?? record[key] as? Bool
    }

    private func integer(_ record: CKRecord, _ key: String) -> Int? {
        (record[key] as? NSNumber)?.intValue ?? record[key] as? Int
    }

    private func int64(_ record: CKRecord, _ key: String) -> Int64? {
        (record[key] as? NSNumber)?.int64Value ?? record[key] as? Int64
    }
}

private enum CloudStoreError: Error {
    case invalidRecordArchive
}
