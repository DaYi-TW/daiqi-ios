import Foundation
import SwiftData

@MainActor
protocol ActivityRepositoryProtocol {
    @discardableResult
    func createActivity(
        title: String,
        kind: TripActivityKind,
        destination: String,
        departureAt: Date,
        transportation: String
    ) throws -> TripActivity

    @discardableResult
    func addItem(
        to activity: TripActivity,
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        importance: ItemImportance,
        requiresPeerVerification: Bool
    ) throws -> PackingItem

    func markPrepared(_ item: PackingItem, actorID: String) throws
    func markPending(_ item: PackingItem, actorID: String) throws
    func markLoaded(_ item: PackingItem, actorID: String) throws
    func markUnloaded(_ item: PackingItem, actorID: String) throws
    func reportProblem(_ item: PackingItem, message: String, actorID: String) throws
    func resolveProblemAsPrepared(_ item: PackingItem, actorID: String) throws
    func peerVerify(_ item: PackingItem, verifierMemberID: UUID, actorID: String) throws
    func reassign(_ item: PackingItem, actorID: String) throws
    func resolveAtDeparture(
        _ item: PackingItem,
        resolution: DepartureResolution,
        note: String,
        actorID: String
    ) throws
    func delayDeparture(_ activity: TripActivity, until: Date, actorID: String) throws
    func confirmDeparture(_ activity: TripActivity, actorID: String) throws
    func updateItem(
        _ item: PackingItem,
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        storageLocation: String,
        importance: ItemImportance,
        requiresPeerVerification: Bool,
        actorID: String
    ) throws
    func deleteItem(_ item: PackingItem, actorID: String) throws
    func reorderItems(
        activityID: UUID,
        orderedItems: [PackingItem],
        actorID: String
    ) throws
    func applyTemplate(
        _ drafts: [PackingItemDraft],
        named templateName: String,
        to activity: TripActivity,
        actorID: String
    ) throws -> BatchInsertResult
    func acceptSuggestions(
        _ drafts: [PackingItemDraft],
        to activity: TripActivity,
        actorID: String
    ) throws -> BatchInsertResult
    func addDraftMember(
        to activity: TripActivity,
        displayName: String,
        actorID: String
    ) throws -> ActivityMember
    func removeMember(_ member: ActivityMember, actorID: String) throws
    func assign(_ item: PackingItem, to member: ActivityMember, actorID: String) throws
    func addManagedProfile(
        to activity: TripActivity,
        name: String,
        kind: ManagedProfileKind,
        managerMemberID: UUID,
        actorID: String
    ) throws -> ManagedProfile
    func removeManagedProfile(_ profile: ManagedProfile, actorID: String) throws
    func rejectVerification(
        _ item: PackingItem,
        verifierMemberID: UUID,
        note: String,
        actorID: String
    ) throws
    func deleteActivity(_ activity: TripActivity) throws
}

enum PackingWorkflowError: LocalizedError {
    case itemMustBePrepared
    case itemIsNotWaitingForVerification
    case ownerCannotSelfVerify
    case departureMustBeInFuture
    case unresolvedImportantItems(Int)

    var errorDescription: String? {
        switch self {
        case .itemMustBePrepared:
            "必須先確認物品已備妥，才能標記為已裝載。"
        case .itemIsNotWaitingForVerification:
            "這件物品目前不在等待複核狀態。"
        case .ownerCannotSelfVerify:
            "主要負責人不能複核自己負責的重要物品。"
        case .departureMustBeInFuture:
            "新的出發時間必須晚於現在。"
        case .unresolvedImportantItems(let count):
            "仍有 \(count) 件重要物品沒有完成複核或留下領隊決定。"
        }
    }
}

enum MemberWorkflowError: LocalizedError {
    case displayNameRequired
    case leaderCannotBeRemoved
    case profileManagerMissing

    var errorDescription: String? {
        switch self {
        case .displayNameRequired:
            "請輸入成員或代管對象名稱。"
        case .leaderCannotBeRemoved:
            "活動領隊不能直接移除；請先完成領隊轉移。"
        case .profileManagerMissing:
            "找不到代管負責人，請先加入活動成員。"
        }
    }
}

@MainActor
final class LocalActivityRepository: ActivityRepositoryProtocol {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func createActivity(
        title: String,
        kind: TripActivityKind,
        destination: String,
        departureAt: Date,
        transportation: String
    ) throws -> TripActivity {
        let activity = TripActivity(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind,
            destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
            departureAt: departureAt,
            transportation: transportation.trimmingCharacters(in: .whitespacesAndNewlines),
            status: .preparing,
            cloudScope: .pendingUpload
        )
        context.insert(activity)

        let leader = ActivityMember(
            activityID: activity.id,
            userID: "local-user",
            displayName: "我",
            role: .leader,
            invitationStatus: .accepted,
            joinedAt: Date()
        )
        context.insert(leader)
        context.insert(operation(
            activityID: activity.id,
            action: .created,
            actorID: "local-user",
            note: "在本機建立活動"
        ))
        try context.save()
        return activity
    }

    @discardableResult
    func addItem(
        to activity: TripActivity,
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        importance: ItemImportance,
        requiresPeerVerification: Bool
    ) throws -> PackingItem {
        let activityID = activity.id
        var descriptor = FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        )
        descriptor.sortBy = [SortDescriptor(\PackingItem.sortIndex, order: .reverse)]
        descriptor.fetchLimit = 1
        let nextIndex = (try context.fetch(descriptor).first?.sortIndex ?? -1) + 1

        let members = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let localLeader = members.first {
            $0.userID == "local-user" && $0.role == .leader
        }

        let item = PackingItem(
            activityID: activity.id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category.trimmingCharacters(in: .whitespacesAndNewlines),
            quantity: quantity,
            unit: unit.trimmingCharacters(in: .whitespacesAndNewlines),
            importance: importance,
            requiresPeerVerification: requiresPeerVerification,
            ownerMemberID: localLeader?.id,
            sortIndex: nextIndex
        )
        context.insert(item)
        activity.updatedAt = Date()
        activity.syncState = .pendingUpload
        try context.save()
        return item
    }

    func markPrepared(_ item: PackingItem, actorID: String) throws {
        item.status = .prepared
        item.preparedAt = Date()
        item.problemNote = ""
        item.departureResolution = nil
        item.departureResolutionNote = ""
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .prepared,
            actorID: actorID
        ))
        try context.save()
    }

    func markPending(_ item: PackingItem, actorID: String) throws {
        item.status = .accepted
        item.preparedAt = nil
        item.loadedAt = nil
        item.verifiedAt = nil
        item.verifierMemberID = nil
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .preparationReopened,
            actorID: actorID,
            note: "取消備妥狀態"
        ))
        try context.save()
    }

    func markLoaded(_ item: PackingItem, actorID: String) throws {
        guard item.status == .prepared else {
            throw PackingWorkflowError.itemMustBePrepared
        }

        item.loadedAt = Date()
        item.updatedAt = Date()
        item.status = item.importance == .important && item.requiresPeerVerification
            ? .waitingForVerification
            : .loaded
        try updateActivity(item.activityID) { activity in
            if activity.status == .preparing || activity.status == .draft {
                activity.status = .loading
            }
        }
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .loaded,
            actorID: actorID,
            note: item.storageLocation.isEmpty ? nil : "放置於\(item.storageLocation)"
        ))
        try context.save()
    }

    func markUnloaded(_ item: PackingItem, actorID: String) throws {
        item.status = .prepared
        item.loadedAt = nil
        item.verifiedAt = nil
        item.verifierMemberID = nil
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .unloaded,
            actorID: actorID
        ))
        try context.save()
    }

    func reportProblem(_ item: PackingItem, message: String, actorID: String) throws {
        let normalized = message.trimmingCharacters(in: .whitespacesAndNewlines)
        item.status = .problem
        item.problemNote = normalized.isEmpty ? "需要處理" : normalized
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .problemReported,
            actorID: actorID,
            note: item.problemNote
        ))
        try context.save()
    }

    func resolveProblemAsPrepared(_ item: PackingItem, actorID: String) throws {
        item.status = .prepared
        item.preparedAt = Date()
        item.problemNote = ""
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .problemResolved,
            actorID: actorID,
            note: "問題已處理，物品已備妥"
        ))
        try context.save()
    }

    func peerVerify(_ item: PackingItem, verifierMemberID: UUID, actorID: String) throws {
        guard item.status == .waitingForVerification else {
            throw PackingWorkflowError.itemIsNotWaitingForVerification
        }
        guard item.ownerMemberID != verifierMemberID else {
            throw PackingWorkflowError.ownerCannotSelfVerify
        }

        item.status = .verified
        item.verifierMemberID = verifierMemberID
        item.verifiedAt = Date()
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .peerVerified,
            actorID: actorID
        ))
        try context.save()
    }

    func reassign(_ item: PackingItem, actorID: String) throws {
        item.status = .accepted
        item.ownerMemberID = nil
        item.verifierMemberID = nil
        item.preparedAt = nil
        item.loadedAt = nil
        item.verifiedAt = nil
        item.problemNote = "等待重新分派"
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .reassigned,
            actorID: actorID,
            note: "領隊已將物品移回待分派"
        ))
        try context.save()
    }

    func resolveAtDeparture(
        _ item: PackingItem,
        resolution: DepartureResolution,
        note: String,
        actorID: String
    ) throws {
        item.status = .waivedAtDeparture
        item.departureResolution = resolution
        item.departureResolutionNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        item.updatedAt = Date()
        let action: OperationAction = resolution == .substituted ? .substituted : .waivedAtDeparture
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: action,
            actorID: actorID,
            note: [resolution.title, item.departureResolutionNote]
                .filter { !$0.isEmpty }
                .joined(separator: "：")
        ))
        try context.save()
    }

    func delayDeparture(_ activity: TripActivity, until: Date, actorID: String) throws {
        guard until > Date() else { throw PackingWorkflowError.departureMustBeInFuture }
        let original = activity.departureAt
        activity.departureAt = until
        activity.updatedAt = Date()
        context.insert(operation(
            activityID: activity.id,
            action: .departureDelayed,
            actorID: actorID,
            note: "出發時間由 \(original.formatted()) 延後至 \(until.formatted())"
        ))
        try context.save()
    }

    func confirmDeparture(_ activity: TripActivity, actorID: String) throws {
        let activityID = activity.id
        let items = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let unresolvedCount = items.filter {
            $0.importance == .important && !$0.isDepartureResolved
        }.count
        guard unresolvedCount == 0 else {
            throw PackingWorkflowError.unresolvedImportantItems(unresolvedCount)
        }

        activity.status = .departed
        activity.remindersEnabled = false
        activity.updatedAt = Date()
        context.insert(operation(
            activityID: activity.id,
            action: .departed,
            actorID: actorID,
            note: "完成出發前總檢查"
        ))
        try context.save()
    }

    func updateItem(
        _ item: PackingItem,
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        storageLocation: String,
        importance: ItemImportance,
        requiresPeerVerification: Bool,
        actorID: String
    ) throws {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else { return }

        item.name = normalizedName
        item.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
        item.quantity = max(quantity, 1)
        item.unit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        item.storageLocation = storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        item.importance = importance
        item.requiresPeerVerification = importance == .important && requiresPeerVerification
        item.updatedAt = Date()

        if item.status == .waitingForVerification && !item.requiresPeerVerification {
            item.status = .loaded
            item.verifierMemberID = nil
            item.verifiedAt = nil
        } else if item.status == .loaded && item.requiresPeerVerification {
            item.status = .waitingForVerification
        }

        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .itemEdited,
            actorID: actorID,
            note: "更新物品資料"
        ))
        try updateActivity(item.activityID) { _ in }
        try context.save()
    }

    func deleteItem(_ item: PackingItem, actorID: String) throws {
        let activityID = item.activityID
        let itemID = item.id
        let name = item.name
        context.insert(operation(
            activityID: activityID,
            itemID: itemID,
            action: .itemDeleted,
            actorID: actorID,
            note: "刪除物品：\(name)"
        ))
        context.delete(item)
        try updateActivity(activityID) { _ in }
        try context.save()
    }

    func reorderItems(
        activityID: UUID,
        orderedItems: [PackingItem],
        actorID: String
    ) throws {
        for (index, item) in orderedItems.enumerated() {
            item.sortIndex = index
            item.updatedAt = Date()
        }
        context.insert(operation(
            activityID: activityID,
            action: .itemsReordered,
            actorID: actorID,
            note: "調整清單順序"
        ))
        try updateActivity(activityID) { _ in }
        try context.save()
    }

    func applyTemplate(
        _ drafts: [PackingItemDraft],
        named templateName: String,
        to activity: TripActivity,
        actorID: String
    ) throws -> BatchInsertResult {
        try insertDrafts(
            drafts,
            into: activity,
            action: .templateApplied,
            eventNote: "套用範本：\(templateName)",
            actorID: actorID
        )
    }

    func acceptSuggestions(
        _ drafts: [PackingItemDraft],
        to activity: TripActivity,
        actorID: String
    ) throws -> BatchInsertResult {
        try insertDrafts(
            drafts,
            into: activity,
            action: .suggestionAccepted,
            eventNote: "採納待審建議",
            actorID: actorID
        )
    }

    @discardableResult
    func addDraftMember(
        to activity: TripActivity,
        displayName: String,
        actorID: String
    ) throws -> ActivityMember {
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw MemberWorkflowError.displayNameRequired }

        let member = ActivityMember(
            activityID: activity.id,
            displayName: name,
            role: .member,
            invitationStatus: .localDraft
        )
        context.insert(member)
        context.insert(operation(
            activityID: activity.id,
            action: .memberAdded,
            actorID: actorID,
            note: "新增待邀請成員：\(name)"
        ))
        activity.updatedAt = Date()
        try context.save()
        return member
    }

    func removeMember(_ member: ActivityMember, actorID: String) throws {
        guard member.role != .leader else { throw MemberWorkflowError.leaderCannotBeRemoved }
        let activityID = member.activityID
        let memberID = member.id
        let items = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        for item in items {
            if item.ownerMemberID == memberID {
                item.ownerMemberID = nil
                item.verifierMemberID = nil
                item.status = .accepted
                item.preparedAt = nil
                item.loadedAt = nil
                item.verifiedAt = nil
                item.problemNote = "成員已移除，等待重新分派"
                item.updatedAt = Date()
            } else if item.verifierMemberID == memberID {
                item.verifierMemberID = nil
                item.verifiedAt = nil
                if item.requiresPeerVerification && item.loadedAt != nil {
                    item.status = .waitingForVerification
                }
            }
        }
        context.insert(operation(
            activityID: activityID,
            action: .memberRemoved,
            actorID: actorID,
            note: "移除成員：\(member.displayName)"
        ))
        context.delete(member)
        try updateActivity(activityID) { _ in }
        try context.save()
    }

    func assign(_ item: PackingItem, to member: ActivityMember, actorID: String) throws {
        item.ownerMemberID = member.id
        item.verifierMemberID = nil
        item.verifiedAt = nil
        if item.loadedAt != nil {
            item.status = item.requiresPeerVerification ? .waitingForVerification : .loaded
        }
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .assigned,
            actorID: actorID,
            note: "指派給\(member.displayName)"
        ))
        try updateActivity(item.activityID) { _ in }
        try context.save()
    }

    @discardableResult
    func addManagedProfile(
        to activity: TripActivity,
        name: String,
        kind: ManagedProfileKind,
        managerMemberID: UUID,
        actorID: String
    ) throws -> ManagedProfile {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else { throw MemberWorkflowError.displayNameRequired }

        let activityID = activity.id
        let members = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        guard members.contains(where: { $0.id == managerMemberID }) else {
            throw MemberWorkflowError.profileManagerMissing
        }

        let profile = ManagedProfile(
            activityID: activity.id,
            name: normalizedName,
            kind: kind,
            managerMemberID: managerMemberID
        )
        context.insert(profile)
        context.insert(operation(
            activityID: activity.id,
            action: .managedProfileAdded,
            actorID: actorID,
            note: "新增代管對象：\(normalizedName)"
        ))
        activity.updatedAt = Date()
        try context.save()
        return profile
    }

    func removeManagedProfile(_ profile: ManagedProfile, actorID: String) throws {
        context.insert(operation(
            activityID: profile.activityID,
            action: .managedProfileRemoved,
            actorID: actorID,
            note: "移除代管對象：\(profile.name)"
        ))
        let activityID = profile.activityID
        context.delete(profile)
        try updateActivity(activityID) { _ in }
        try context.save()
    }

    func rejectVerification(
        _ item: PackingItem,
        verifierMemberID: UUID,
        note: String,
        actorID: String
    ) throws {
        guard item.status == .waitingForVerification else {
            throw PackingWorkflowError.itemIsNotWaitingForVerification
        }
        guard item.ownerMemberID != verifierMemberID else {
            throw PackingWorkflowError.ownerCannotSelfVerify
        }

        let normalizedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        item.status = .problem
        item.problemNote = normalizedNote.isEmpty ? "複核未通過" : normalizedNote
        item.verifierMemberID = verifierMemberID
        item.updatedAt = Date()
        context.insert(operation(
            activityID: item.activityID,
            itemID: item.id,
            action: .verificationRejected,
            actorID: actorID,
            note: item.problemNote
        ))
        try context.save()
    }

    func deleteActivity(_ activity: TripActivity) throws {
        let activityID = activity.id
        try deleteAll(PackingItem.self, where: #Predicate { $0.activityID == activityID })
        try deleteAll(ActivityMember.self, where: #Predicate { $0.activityID == activityID })
        try deleteAll(ManagedProfile.self, where: #Predicate { $0.activityID == activityID })
        try deleteAll(OperationEvent.self, where: #Predicate { $0.activityID == activityID })
        context.delete(activity)
        try context.save()
    }

    private func operation(
        activityID: UUID,
        itemID: UUID? = nil,
        action: OperationAction,
        actorID: String,
        note: String? = nil
    ) -> OperationEvent {
        OperationEvent(
            activityID: activityID,
            itemID: itemID,
            action: action,
            actorID: actorID,
            clientSequence: Int64(Date().timeIntervalSince1970 * 1_000),
            note: note
        )
    }

    private func insertDrafts(
        _ drafts: [PackingItemDraft],
        into activity: TripActivity,
        action: OperationAction,
        eventNote: String,
        actorID: String
    ) throws -> BatchInsertResult {
        let activityID = activity.id
        let existingItems = try context.fetch(FetchDescriptor<PackingItem>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        var existingNames = Set(existingItems.map { normalizedName($0.name) })
        var nextIndex = (existingItems.map(\.sortIndex).max() ?? -1) + 1

        let members = try context.fetch(FetchDescriptor<ActivityMember>(
            predicate: #Predicate { $0.activityID == activityID }
        ))
        let localLeader = members.first {
            $0.userID == "local-user" && $0.role == .leader
        }

        var insertedCount = 0
        var duplicateCount = 0
        for draft in drafts {
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            guard existingNames.insert(normalizedName(name)).inserted else {
                duplicateCount += 1
                continue
            }

            context.insert(PackingItem(
                activityID: activity.id,
                name: name,
                category: draft.category,
                quantity: draft.quantity,
                unit: draft.unit,
                importance: draft.importance,
                requiresPeerVerification: draft.requiresPeerVerification,
                ownerMemberID: localLeader?.id,
                storageLocation: draft.storageLocation,
                reason: draft.reason,
                source: draft.source,
                sortIndex: nextIndex
            ))
            nextIndex += 1
            insertedCount += 1
        }

        if insertedCount > 0 {
            context.insert(operation(
                activityID: activity.id,
                action: action,
                actorID: actorID,
                note: "\(eventNote)，新增 \(insertedCount) 件，略過重複 \(duplicateCount) 件"
            ))
            activity.updatedAt = Date()
            activity.syncState = .pendingUpload
            try context.save()
        }

        return BatchInsertResult(
            insertedCount: insertedCount,
            duplicateCount: duplicateCount
        )
    }

    private func normalizedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "zh-Hant-TW")
            )
    }

    private func updateActivity(
        _ activityID: UUID,
        mutation: (TripActivity) -> Void
    ) throws {
        let activity = try context.fetch(FetchDescriptor<TripActivity>(
            predicate: #Predicate { $0.id == activityID }
        )).first
        if let activity {
            mutation(activity)
            activity.updatedAt = Date()
            activity.syncState = .pendingUpload
        }
    }

    private func deleteAll<Model: PersistentModel>(
        _ type: Model.Type,
        where predicate: Predicate<Model>
    ) throws {
        let models = try context.fetch(FetchDescriptor<Model>(predicate: predicate))
        models.forEach { context.delete($0) }
    }
}
