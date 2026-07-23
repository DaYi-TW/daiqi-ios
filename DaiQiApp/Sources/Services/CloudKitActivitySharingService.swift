@preconcurrency import CloudKit
import SwiftData
import UIKit

@MainActor
final class CloudKitActivitySharingService: ActivitySharingServicing {
    private let modelContainer: ModelContainer
    private let container: CKContainer
    private let coordinator: ActivityShareCoordinator
    private var retainedDelegate: ActivitySharingControllerDelegate?

    init(modelContainer: ModelContainer, containerIdentifier: String) {
        self.modelContainer = modelContainer
        container = CKContainer(identifier: containerIdentifier)
        coordinator = ActivityShareCoordinator(containerIdentifier: containerIdentifier)
    }

    func makeSharingController(
        activityID: UUID,
        title: String
    ) async throws -> UICloudSharingController {
        let context = ModelContext(modelContainer)
        guard let activity = try context.fetch(FetchDescriptor<TripActivity>(
            predicate: #Predicate { $0.id == activityID }
        )).first,
              let zoneName = activity.cloudZoneName,
              let rootRecordName = activity.cloudRootRecordName else {
            throw CloudSharingError.activityNotUploaded
        }

        let recordID = CKRecord.ID(
            recordName: rootRecordName,
            zoneID: CKRecordZone.ID(
                zoneName: zoneName,
                ownerName: CKCurrentUserDefaultName
            )
        )
        let activityRecord = try await container.privateCloudDatabase.record(for: recordID)
        let delegate = ActivitySharingControllerDelegate(title: title) {}
        retainedDelegate = delegate

        if let shareReference = activityRecord.share,
           let existingShare = try await container.privateCloudDatabase.record(
               for: shareReference.recordID
           ) as? CKShare {
            let controller = UICloudSharingController(share: existingShare, container: container)
            controller.delegate = delegate
            controller.availablePermissions = [.allowPrivate, .allowReadWrite]
            return controller
        }

        return try await coordinator.makeSharingController(
            activityRecord: activityRecord,
            title: title,
            delegate: delegate
        )
    }
}

enum CloudSharingError: LocalizedError {
    case activityNotUploaded

    var errorDescription: String? {
        "活動尚未完成 iCloud 上傳，請先確認網路與 iCloud 登入狀態。"
    }
}
