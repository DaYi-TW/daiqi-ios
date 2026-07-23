@preconcurrency import CloudKit
import Foundation

struct CreatedCloudActivity {
    let zone: CKRecordZone
    let activityRecord: CKRecord
    let itemRecords: [CKRecord]
    let memberRecords: [CKRecord]
    let profileRecords: [CKRecord]
    let templateRecords: [CKRecord]
    let templateItemRecords: [CKRecord]
}

actor ActivityCloudRepository {
    private let container: CKContainer
    private let privateDatabase: CKDatabase
    private let localStore: any CloudSyncLocalStoring
    private let privateSync: CloudSyncCoordinator
    private let sharedSync: CloudSyncCoordinator

    init(
        containerIdentifier: String,
        localStore: any CloudSyncLocalStoring = PrototypeLocalStore()
    ) {
        let container = CKContainer(identifier: containerIdentifier)

        self.container = container
        self.privateDatabase = container.privateCloudDatabase
        self.localStore = localStore
        self.privateSync = CloudSyncCoordinator(
            database: container.privateCloudDatabase,
            localStore: localStore
        )
        self.sharedSync = CloudSyncCoordinator(
            database: container.sharedCloudDatabase,
            localStore: localStore
        )
    }

    func startSync() async {
        async let privateStart: Void = privateSync.start()
        async let sharedStart: Void = sharedSync.start()
        _ = await (privateStart, sharedStart)
    }

    /// 建立活動時使用專屬 custom zone，讓根活動與所有子項目可被分享。
    func createActivity(
        _ draft: CloudKitSchema.ActivityDraft,
        items: [CloudKitSchema.PackingItemDraft],
        members: [CloudKitSchema.ActivityMemberDraft] = [],
        profiles: [CloudKitSchema.ManagedProfileDraft] = [],
        templates: [CloudKitSchema.PackingTemplateDraft] = [],
        templateItems: [CloudKitSchema.TemplateItemDraft] = []
    ) async throws -> CreatedCloudActivity {
        let zone = CKRecordZone(zoneName: "Activity-\(draft.id.uuidString)")
        _ = try await privateDatabase.save(zone)

        let activityRecord = CloudKitSchema.activityRecord(from: draft, zoneID: zone.zoneID)
        let itemRecords = items.map {
            CloudKitSchema.packingItemRecord(from: $0, activityRecord: activityRecord)
        }
        let memberRecords = members.map {
            CloudKitSchema.activityMemberRecord(from: $0, activityRecord: activityRecord)
        }
        let profileRecords = profiles.map {
            CloudKitSchema.managedProfileRecord(from: $0, activityRecord: activityRecord)
        }
        let templateRecords = templates.map {
            CloudKitSchema.packingTemplateRecord(from: $0, activityRecord: activityRecord)
        }
        let templatesByID = Dictionary(uniqueKeysWithValues: templateRecords.compactMap { record in
            UUID(uuidString: record.recordID.recordName).map { ($0, record) }
        })
        let templateItemRecords = templateItems.compactMap { draft in
            templatesByID[draft.templateID].map {
                CloudKitSchema.templateItemRecord(from: draft, templateRecord: $0)
            }
        }
        let recordsToSave = [activityRecord] + itemRecords + memberRecords + profileRecords
            + templateRecords + templateItemRecords

        let saveResults = try await privateDatabase.modifyRecords(
            saving: recordsToSave,
            deleting: [],
            savePolicy: .ifServerRecordUnchanged,
            atomically: true
        ).saveResults

        var savedRecordsByID: [CKRecord.ID: CKRecord] = [:]
        for (_, result) in saveResults {
            let savedRecord = try result.get()
            savedRecordsByID[savedRecord.recordID] = savedRecord
        }
        await localStore.upsert(Array(savedRecordsByID.values))

        let savedActivityRecord = savedRecordsByID[activityRecord.recordID] ?? activityRecord
        let savedItemRecords = itemRecords.map {
            savedRecordsByID[$0.recordID] ?? $0
        }
        let savedMemberRecords = memberRecords.map { savedRecordsByID[$0.recordID] ?? $0 }
        let savedProfileRecords = profileRecords.map { savedRecordsByID[$0.recordID] ?? $0 }
        let savedTemplateRecords = templateRecords.map { savedRecordsByID[$0.recordID] ?? $0 }
        let savedTemplateItemRecords = templateItemRecords.map { savedRecordsByID[$0.recordID] ?? $0 }

        return CreatedCloudActivity(
            zone: zone,
            activityRecord: savedActivityRecord,
            itemRecords: savedItemRecords,
            memberRecords: savedMemberRecords,
            profileRecords: savedProfileRecords,
            templateRecords: savedTemplateRecords,
            templateItemRecords: savedTemplateItemRecords
        )
    }

    /// 裝載／交接／總檢查先寫入本機，再排入同步。離線不會阻塞使用者操作。
    func appendOperation(
        _ draft: CloudKitSchema.OperationEventDraft,
        activityRecordID: CKRecord.ID,
        databaseScope: CKDatabase.Scope
    ) async throws {
        guard let activityRecord = await localStore.record(for: activityRecordID) else {
            throw RepositoryError.activityNotFound
        }

        let eventRecord = CloudKitSchema.operationEventRecord(
            from: draft,
            activityRecord: activityRecord
        )

        switch databaseScope {
        case .private:
            await privateSync.scheduleSave(eventRecord)
        case .shared:
            await sharedSync.scheduleSave(eventRecord)
        case .public:
            throw RepositoryError.publicDatabaseUnsupported
        @unknown default:
            throw RepositoryError.unsupportedDatabaseScope
        }
    }

    func refreshSharedActivities() async throws {
        try await sharedSync.fetchNow()
    }

    func refreshAllActivities() async throws {
        async let privateFetch: Void = privateSync.fetchNow()
        async let sharedFetch: Void = sharedSync.fetchNow()
        _ = try await (privateFetch, sharedFetch)
    }

    func saveActivitySnapshot(
        _ draft: CloudKitSchema.ActivityDraft,
        items: [CloudKitSchema.PackingItemDraft],
        members: [CloudKitSchema.ActivityMemberDraft],
        profiles: [CloudKitSchema.ManagedProfileDraft],
        templates: [CloudKitSchema.PackingTemplateDraft],
        templateItems: [CloudKitSchema.TemplateItemDraft],
        zoneName: String
    ) async {
        let zoneID = CKRecordZone.ID(
            zoneName: zoneName,
            ownerName: CKCurrentUserDefaultName
        )
        let activityRecord = CloudKitSchema.activityRecord(from: draft, zoneID: zoneID)
        await privateSync.scheduleSave(activityRecord)

        let itemRecords = items.map {
            CloudKitSchema.packingItemRecord(from: $0, activityRecord: activityRecord)
        }
        for record in itemRecords {
            await privateSync.scheduleSave(record)
        }

        let memberRecords = members.map {
            CloudKitSchema.activityMemberRecord(from: $0, activityRecord: activityRecord)
        }
        for record in memberRecords {
            await privateSync.scheduleSave(record)
        }

        let profileRecords = profiles.map {
            CloudKitSchema.managedProfileRecord(from: $0, activityRecord: activityRecord)
        }
        for record in profileRecords {
            await privateSync.scheduleSave(record)
        }

        let templateRecords = templates.map {
            CloudKitSchema.packingTemplateRecord(from: $0, activityRecord: activityRecord)
        }
        for record in templateRecords {
            await privateSync.scheduleSave(record)
        }
        let templatesByID = Dictionary(uniqueKeysWithValues: templateRecords.compactMap { record in
            UUID(uuidString: record.recordID.recordName).map { ($0, record) }
        })
        let templateItemRecords = templateItems.compactMap { draft in
            templatesByID[draft.templateID].map {
                CloudKitSchema.templateItemRecord(from: draft, templateRecord: $0)
            }
        }
        for record in templateItemRecords {
            await privateSync.scheduleSave(record)
        }

        let activeRecordIDs = Set(
            (itemRecords + memberRecords + profileRecords + templateRecords + templateItemRecords)
                .map(\.recordID)
        )
        let cachedRecords = await privateSync.records(in: zoneID)
        let childTypes = Set([
            CloudKitSchema.RecordType.packingItem,
            CloudKitSchema.RecordType.activityMember,
            CloudKitSchema.RecordType.managedProfile,
            CloudKitSchema.RecordType.packingTemplate,
            CloudKitSchema.RecordType.templateItem
        ])
        for record in cachedRecords where childTypes.contains(record.recordType)
            && !activeRecordIDs.contains(record.recordID) {
            await privateSync.scheduleDelete(record.recordID)
        }
    }

    func flushPrivateChanges() async throws {
        try await privateSync.sendNow()
        if let persistenceError = await privateSync.persistenceError() {
            throw RepositoryError.localPersistenceFailed(persistenceError)
        }
    }

    enum RepositoryError: Error {
        case activityNotFound
        case publicDatabaseUnsupported
        case unsupportedDatabaseScope
        case localPersistenceFailed(String)
    }
}
