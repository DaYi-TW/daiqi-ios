@preconcurrency import CloudKit
import UIKit

final class ShareAcceptanceCoordinator: @unchecked Sendable {
    func accept(metadata: CKShare.Metadata) async throws -> CKRecord.ID {
        try await withCheckedThrowingContinuation { continuation in
            let container = CKContainer(identifier: metadata.containerIdentifier)
            let operation = CKAcceptSharesOperation(shareMetadatas: [metadata])
            let state = LockedAcceptanceState()

            operation.perShareResultBlock = { acceptedMetadata, result in
                switch result {
                case .success:
                    state.save(rootRecordID: acceptedMetadata.hierarchicalRootRecordID)
                case .failure(let error):
                    state.save(error: error)
                }
            }

            operation.acceptSharesResultBlock = { result in
                switch result {
                case .failure(let error):
                    continuation.resume(throwing: error)
                case .success:
                    let snapshot = state.snapshot()
                    if let error = snapshot.error {
                        continuation.resume(throwing: error)
                    } else if let rootRecordID = snapshot.rootRecordID {
                        continuation.resume(returning: rootRecordID)
                    } else {
                        continuation.resume(throwing: AcceptanceError.missingRootRecordID)
                    }
                }
            }

            operation.qualityOfService = .utility
            container.add(operation)
        }
    }

    enum AcceptanceError: Error {
        case missingRootRecordID
    }
}

private final class LockedAcceptanceState: @unchecked Sendable {
    private let lock = NSLock()
    private var rootRecordID: CKRecord.ID?
    private var error: (any Error)?

    func save(rootRecordID: CKRecord.ID?) {
        lock.withLock {
            self.rootRecordID = rootRecordID
        }
    }

    func save(error: any Error) {
        lock.withLock {
            self.error = error
        }
    }

    func snapshot() -> (rootRecordID: CKRecord.ID?, error: (any Error)?) {
        lock.withLock {
            (rootRecordID, error)
        }
    }
}

/// SwiftUI App 仍需透過 UIApplicationDelegateAdaptor 配置 scene lifecycle。
@MainActor
final class PrototypeSceneDelegate: UIResponder, UIWindowSceneDelegate {
    private let shareAcceptance = ShareAcceptanceCoordinator()
    var onAcceptedShare: ((CKRecord.ID) -> Void)?
    var onShareAcceptanceError: ((any Error) -> Void)?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            accept(metadata)
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata
    ) {
        accept(cloudKitShareMetadata)
    }

    private func accept(_ metadata: CKShare.Metadata) {
        Task { [weak self] in
            do {
                let rootRecordID = try await shareAcceptance.accept(metadata: metadata)
                self?.onAcceptedShare?(rootRecordID)
            } catch {
                self?.onShareAcceptanceError?(error)
            }
        }
    }
}
