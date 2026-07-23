@preconcurrency import CloudKit
import Foundation
import SwiftData

@MainActor
final class CloudKitActivitySyncService: ActivitySyncServicing {
    private let modelContainer: ModelContainer
    private let repository: ActivityCloudRepository
    private var hasStarted = false

    init(modelContainer: ModelContainer, containerIdentifier: String) {
        self.modelContainer = modelContainer
        let cloudStore = SwiftDataCloudStore(container: modelContainer)
        repository = ActivityCloudRepository(
            containerIdentifier: containerIdentifier,
            localStore: cloudStore
        )
    }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        await repository.startSync()
    }

    func requestSync() async throws {
        await start()
        try await repository.refreshAllActivities()
        let snapshots = try pendingSnapshots()

        var uploadedActivityIDs: [UUID] = []
        var uploadedEventIDs: [UUID] = []
        for snapshot in snapshots {
            let zoneName: String
            let rootRecordName: String
            if let existingZone = snapshot.cloudZoneName,
               let existingRoot = snapshot.cloudRootRecordName {
                zoneName = existingZone
                rootRecordName = existingRoot
                await repository.saveActivitySnapshot(
                    snapshot.activityDraft,
                    items: snapshot.itemDrafts,
                    members: snapshot.memberDrafts,
                    profiles: snapshot.profileDrafts,
                    templates: snapshot.templateDrafts,
                    templateItems: snapshot.templateItemDrafts,
                    zoneName: zoneName
                )
            } else {
                let created = try await repository.createActivity(
                    snapshot.activityDraft,
                    items: snapshot.itemDrafts,
                    members: snapshot.memberDrafts,
                    profiles: snapshot.profileDrafts,
                    templates: snapshot.templateDrafts,
                    templateItems: snapshot.templateItemDrafts
                )
                zoneName = created.zone.zoneID.zoneName
                rootRecordName = created.activityRecord.recordID.recordName
                try saveCloudIdentity(
                    activityID: snapshot.id,
                    zoneName: zoneName,
                    rootRecordName: rootRecordName
                )
            }

            let rootRecordID = CKRecord.ID(
                recordName: rootRecordName,
                zoneID: CKRecordZone.ID(
                    zoneName: zoneName,
                    ownerName: CKCurrentUserDefaultName
                )
            )
            for event in snapshot.events {
                try await repository.appendOperation(
                    event.draft,
                    activityRecordID: rootRecordID,
                    databaseScope: .private
                )
                uploadedEventIDs.append(event.id)
            }
            uploadedActivityIDs.append(snapshot.id)
        }

        if !snapshots.isEmpty {
            try await repository.flushPrivateChanges()
            try markUploaded(
                activityIDs: uploadedActivityIDs,
                eventIDs: uploadedEventIDs
            )
        }
    }

    private func pendingSnapshots() throws -> [PendingActivitySnapshot] {
        let context = ModelContext(modelContainer)
        let activities = try context.fetch(FetchDescriptor<TripActivity>())
        let allItems = try context.fetch(FetchDescriptor<PackingItem>())
        let allEvents = try context.fetch(FetchDescriptor<OperationEvent>())
        let allMembers = try context.fetch(FetchDescriptor<ActivityMember>())
        let allProfiles = try context.fetch(FetchDescriptor<ManagedProfile>())
        let allTemplates = try context.fetch(FetchDescriptor<PackingTemplate>())
        let allTemplateItems = try context.fetch(FetchDescriptor<TemplateItem>())

        return activities.compactMap { activity in
            let events = allEvents.filter {
                $0.activityID == activity.id && $0.syncStateRaw == LocalSyncState.pendingUpload.rawValue
            }
            guard activity.syncState == .pendingUpload || !events.isEmpty else { return nil }
            let items = allItems.filter { $0.activityID == activity.id }
            let sharedTemplates = allTemplates.filter {
                $0.sourceActivityID == activity.id && $0.scope == .sharedGroup
            }
            let sharedTemplateIDs = Set(sharedTemplates.map(\.id))
            return PendingActivitySnapshot(
                id: activity.id,
                cloudZoneName: activity.cloudZoneName,
                cloudRootRecordName: activity.cloudRootRecordName,
                activityDraft: CloudKitSchema.ActivityDraft(
                    id: activity.id,
                    title: activity.title,
                    kind: activity.kind == .camping ? .camping : .travel,
                    destination: activity.destination,
                    departureAt: activity.departureAt,
                    createdAt: activity.createdAt,
                    updatedAt: activity.updatedAt,
                    returnAt: activity.returnAt,
                    transportation: activity.transportation,
                    status: activity.statusRaw,
                    ownerUserID: activity.ownerUserID,
                    remindersEnabled: activity.remindersEnabled
                ),
                itemDrafts: items.map {
                    CloudKitSchema.PackingItemDraft(
                        id: $0.id,
                        name: $0.name,
                        category: $0.category,
                        quantity: $0.quantity,
                        unit: $0.unit,
                        isImportant: $0.importance == .important,
                        needsPeerVerification: $0.requiresPeerVerification,
                        status: $0.statusRaw,
                        ownerMemberID: $0.ownerMemberID,
                        verifierMemberID: $0.verifierMemberID,
                        storageLocation: $0.storageLocation,
                        reason: $0.reason,
                        problemNote: $0.problemNote,
                        source: $0.sourceRaw,
                        sortIndex: $0.sortIndex
                    )
                },
                memberDrafts: allMembers.filter { $0.activityID == activity.id }.map {
                    CloudKitSchema.ActivityMemberDraft(
                        id: $0.id,
                        activityID: $0.activityID,
                        userID: $0.userID,
                        displayName: $0.displayName,
                        role: $0.roleRaw,
                        invitationStatus: $0.invitationStatusRaw,
                        joinedAt: $0.joinedAt,
                        updatedAt: $0.updatedAt
                    )
                },
                profileDrafts: allProfiles.filter { $0.activityID == activity.id }.map {
                    CloudKitSchema.ManagedProfileDraft(
                        id: $0.id,
                        activityID: $0.activityID,
                        name: $0.name,
                        kind: $0.kindRaw,
                        managerMemberID: $0.managerMemberID,
                        note: $0.note,
                        createdAt: $0.createdAt
                    )
                },
                templateDrafts: sharedTemplates.map {
                    CloudKitSchema.PackingTemplateDraft(
                        id: $0.id,
                        name: $0.name,
                        kind: $0.kindRaw,
                        scope: $0.scopeRaw,
                        ownerUserID: $0.ownerUserID,
                        sourceActivityID: $0.sourceActivityID,
                        createdAt: $0.createdAt,
                        updatedAt: $0.updatedAt
                    )
                },
                templateItemDrafts: allTemplateItems.filter {
                    sharedTemplateIDs.contains($0.templateID)
                }.map {
                    CloudKitSchema.TemplateItemDraft(
                        id: $0.id,
                        templateID: $0.templateID,
                        name: $0.name,
                        category: $0.category,
                        quantity: $0.quantity,
                        unit: $0.unit,
                        importance: $0.importanceRaw,
                        needsPeerVerification: $0.requiresPeerVerification,
                        sortIndex: $0.sortIndex
                    )
                },
                events: events.map {
                    PendingEventSnapshot(
                        id: $0.id,
                        draft: CloudKitSchema.OperationEventDraft(
                            id: $0.id,
                            activityID: $0.activityID,
                            itemID: $0.itemID,
                            action: $0.actionRaw,
                            actorID: $0.actorID,
                            occurredAt: $0.occurredAt,
                            clientSequence: $0.clientSequence,
                            note: $0.note
                        )
                    )
                }
            )
        }
    }

    private func saveCloudIdentity(
        activityID: UUID,
        zoneName: String,
        rootRecordName: String
    ) throws {
        let context = ModelContext(modelContainer)
        guard let activity = try context.fetch(FetchDescriptor<TripActivity>(
            predicate: #Predicate { $0.id == activityID }
        )).first else { return }
        activity.cloudZoneName = zoneName
        activity.cloudRootRecordName = rootRecordName
        try context.save()
    }

    private func markUploaded(activityIDs: [UUID], eventIDs: [UUID]) throws {
        let context = ModelContext(modelContainer)
        let activityIDSet = Set(activityIDs)
        let eventIDSet = Set(eventIDs)
        let activities = try context.fetch(FetchDescriptor<TripActivity>())
        let events = try context.fetch(FetchDescriptor<OperationEvent>())
        activities.filter { activityIDSet.contains($0.id) }.forEach {
            $0.syncState = .synced
        }
        events.filter { eventIDSet.contains($0.id) }.forEach {
            $0.syncStateRaw = LocalSyncState.synced.rawValue
        }
        try context.save()
    }
}

private struct PendingActivitySnapshot: Sendable {
    let id: UUID
    let cloudZoneName: String?
    let cloudRootRecordName: String?
    let activityDraft: CloudKitSchema.ActivityDraft
    let itemDrafts: [CloudKitSchema.PackingItemDraft]
    let memberDrafts: [CloudKitSchema.ActivityMemberDraft]
    let profileDrafts: [CloudKitSchema.ManagedProfileDraft]
    let templateDrafts: [CloudKitSchema.PackingTemplateDraft]
    let templateItemDrafts: [CloudKitSchema.TemplateItemDraft]
    let events: [PendingEventSnapshot]
}

private struct PendingEventSnapshot: Sendable {
    let id: UUID
    let draft: CloudKitSchema.OperationEventDraft
}
