@preconcurrency import CloudKit
import Foundation

/// 每個 CloudKit database 各建立一個 coordinator：private 與 shared 不共用 engine。
final actor CloudSyncCoordinator: CKSyncEngineDelegate {
    let database: CKDatabase
    let scope: CKDatabase.Scope

    private let localStore: any CloudSyncLocalStoring
    private var syncEngineStorage: CKSyncEngine?

    init(database: CKDatabase, localStore: any CloudSyncLocalStoring) {
        self.database = database
        self.scope = database.databaseScope
        self.localStore = localStore
    }

    var syncEngine: CKSyncEngine {
        get async {
            if let syncEngineStorage {
                return syncEngineStorage
            }

            let savedState = await localStore.syncState(for: scope)
            var configuration = CKSyncEngine.Configuration(
                database: database,
                stateSerialization: savedState,
                delegate: self
            )
            configuration.automaticallySync = true
            let engine = CKSyncEngine(configuration)
            syncEngineStorage = engine
            return engine
        }
    }

    func start() async {
        _ = await syncEngine
    }

    func scheduleSave(_ record: CKRecord) async {
        await localStore.upsert(record)
        let engine = await syncEngine
        engine.state.add(pendingRecordZoneChanges: [.saveRecord(record.recordID)])
    }

    func scheduleDelete(_ recordID: CKRecord.ID) async {
        await localStore.delete(recordID)
        let engine = await syncEngine
        engine.state.add(pendingRecordZoneChanges: [.deleteRecord(recordID)])
    }

    func scheduleZoneSave(_ zone: CKRecordZone) async {
        let engine = await syncEngine
        engine.state.add(pendingDatabaseChanges: [.saveZone(zone)])
    }

    func fetchNow() async throws {
        let engine = await syncEngine
        try await engine.fetchChanges()
    }

    func sendNow() async throws {
        let engine = await syncEngine
        try await engine.sendChanges()
    }

    func record(for recordID: CKRecord.ID) async -> CKRecord? {
        await localStore.record(for: recordID)
    }

    func records(in zoneID: CKRecordZone.ID) async -> [CKRecord] {
        await localStore.records(in: zoneID)
    }

    func persistenceError() async -> String? {
        await localStore.persistenceError()
    }

    func handleEvent(
        _ event: CKSyncEngine.Event,
        syncEngine: CKSyncEngine
    ) async {
        switch event {
        case .stateUpdate(let update):
            await localStore.saveSyncState(update.stateSerialization, for: scope)

        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications {
                await localStore.upsert(modification.record)
            }
            for deletion in changes.deletions {
                await localStore.delete(deletion.recordID)
            }

        case .fetchedDatabaseChanges(let changes):
            for deletion in changes.deletions {
                let localRecords = await localStore.records(in: deletion.zoneID)
                for record in localRecords {
                    await localStore.delete(record.recordID)
                }
            }

        case .sentRecordZoneChanges(let changes):
            await handleSentRecordZoneChanges(changes, syncEngine: syncEngine)

        case .accountChange(let change):
            // 正式版要依 signIn／signOut／switchAccounts 決定保留、隔離或清除本機資料。
            // 此 spike 只中止沿用舊 state，避免把前一個 iCloud 帳號的 token 帶到新帳號。
            if change.changeType != .signIn {
                await localStore.clearSyncState(for: scope)
                syncEngineStorage = nil
            }

        case .sentDatabaseChanges,
             .willFetchChanges,
             .willFetchRecordZoneChanges,
             .didFetchRecordZoneChanges,
             .didFetchChanges,
             .willSendChanges,
             .didSendChanges:
            break

        @unknown default:
            break
        }
    }

    func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let scopedChanges = syncEngine.state.pendingRecordZoneChanges.filter {
            context.options.scope.contains($0)
        }

        return await CKSyncEngine.RecordZoneChangeBatch(
            pendingChanges: scopedChanges
        ) { [localStore] recordID in
            await localStore.record(for: recordID)
        }
    }

    private func handleSentRecordZoneChanges(
        _ event: CKSyncEngine.Event.SentRecordZoneChanges,
        syncEngine: CKSyncEngine
    ) async {
        for record in event.savedRecords {
            await localStore.upsert(record)
        }

        var pendingRecordChanges: [CKSyncEngine.PendingRecordZoneChange] = []
        var pendingDatabaseChanges: [CKSyncEngine.PendingDatabaseChange] = []

        for failure in event.failedRecordSaves {
            switch failure.error.code {
            case .serverRecordChanged:
                // OperationEvent 是 append-only；同 ID 衝突時以 server record 為準。
                // 可編輯的 Activity／PackingItem 正式版需做欄位級 merge 再重送。
                if let serverRecord = failure.error.serverRecord {
                    await localStore.upsert(serverRecord)
                }

            case .zoneNotFound:
                let zone = CKRecordZone(zoneID: failure.record.recordID.zoneID)
                pendingDatabaseChanges.append(.saveZone(zone))
                pendingRecordChanges.append(.saveRecord(failure.record.recordID))

            case .unknownItem:
                pendingRecordChanges.append(.saveRecord(failure.record.recordID))

            case .networkFailure,
                 .networkUnavailable,
                 .zoneBusy,
                 .serviceUnavailable,
                 .notAuthenticated,
                 .operationCancelled:
                // CKSyncEngine 會保留可重試的 pending change。
                break

            default:
                // 正式版在此送 telemetry，並把無法自動修復的項目呈現在同步狀態 UI。
                break
            }
        }

        syncEngine.state.add(pendingDatabaseChanges: pendingDatabaseChanges)
        syncEngine.state.add(pendingRecordZoneChanges: pendingRecordChanges)
    }
}
