@preconcurrency import CloudKit
import UIKit

@MainActor
final class ActivityShareCoordinator {
    private let container: CKContainer
    private let privateDatabase: CKDatabase
    private var retainedDelegate: (any UICloudSharingControllerDelegate)?

    init(containerIdentifier: String) {
        let container = CKContainer(identifier: containerIdentifier)
        self.container = container
        self.privateDatabase = container.privateCloudDatabase
    }

    /// 分享需要網路與有效 iCloud 帳號；失敗時活動仍保留在本機／private 模式。
    func makeSharingController(
        activityRecord: CKRecord,
        title: String,
        delegate: any UICloudSharingControllerDelegate
    ) async throws -> UICloudSharingController {
        let shareID = CKRecord.ID(
            recordName: UUID().uuidString,
            zoneID: activityRecord.recordID.zoneID
        )
        let share = CKShare(rootRecord: activityRecord, shareID: shareID)
        share[CKShare.SystemFieldKey.title] = title as CKRecordValue
        share.publicPermission = .none

        _ = try await privateDatabase.modifyRecords(
            saving: [activityRecord, share],
            deleting: [],
            savePolicy: .ifServerRecordUnchanged,
            atomically: true
        )

        let controller = UICloudSharingController(share: share, container: container)
        retainedDelegate = delegate
        controller.delegate = delegate
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        return controller
    }
}

@MainActor
final class ActivitySharingControllerDelegate: NSObject, UICloudSharingControllerDelegate {
    private let title: String
    private let onShareChanged: () -> Void

    init(title: String, onShareChanged: @escaping () -> Void) {
        self.title = title
        self.onShareChanged = onShareChanged
    }

    func itemTitle(for csc: UICloudSharingController) -> String? {
        title
    }

    func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
        onShareChanged()
    }

    func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
        onShareChanged()
    }

    func cloudSharingController(
        _ csc: UICloudSharingController,
        failedToSaveShareWithError error: any Error
    ) {
        onShareChanged()
    }
}
