@preconcurrency import CloudKit
import Foundation

protocol CloudSyncLocalStoring: Sendable {
    func upsert(_ record: CKRecord) async
    func upsert(_ newRecords: [CKRecord]) async
    func delete(_ recordID: CKRecord.ID) async
    func record(for recordID: CKRecord.ID) async -> CKRecord?
    func records(in zoneID: CKRecordZone.ID) async -> [CKRecord]
    func saveSyncState(
        _ serialization: CKSyncEngine.State.Serialization,
        for scope: CKDatabase.Scope
    ) async
    func syncState(for scope: CKDatabase.Scope) async -> CKSyncEngine.State.Serialization?
    func clearSyncState(for scope: CKDatabase.Scope) async
    func persistenceError() async -> String?
}

/// 單元測試與 isolated spike 使用；正式 App 注入 SwiftDataCloudStore。
actor PrototypeLocalStore: CloudSyncLocalStoring {
    private var records: [CKRecord.ID: CKRecord] = [:]
    private var stateByScope: [CKDatabase.Scope: CKSyncEngine.State.Serialization] = [:]

    func persistenceError() -> String? { nil }

    func upsert(_ record: CKRecord) {
        records[record.recordID] = record
    }

    func upsert(_ newRecords: [CKRecord]) {
        for record in newRecords {
            records[record.recordID] = record
        }
    }

    func delete(_ recordID: CKRecord.ID) {
        records[recordID] = nil
    }

    func record(for recordID: CKRecord.ID) -> CKRecord? {
        records[recordID]
    }

    func records(in zoneID: CKRecordZone.ID) -> [CKRecord] {
        records.values.filter { $0.recordID.zoneID == zoneID }
    }

    func saveSyncState(
        _ serialization: CKSyncEngine.State.Serialization,
        for scope: CKDatabase.Scope
    ) {
        stateByScope[scope] = serialization
    }

    func syncState(for scope: CKDatabase.Scope) -> CKSyncEngine.State.Serialization? {
        stateByScope[scope]
    }

    func clearSyncState(for scope: CKDatabase.Scope) {
        stateByScope[scope] = nil
    }
}
