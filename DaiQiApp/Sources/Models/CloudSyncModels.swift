import Foundation
import SwiftData

@Model
final class CloudRecordCache {
    @Attribute(.unique) var key: String
    var recordName: String
    var zoneName: String
    var ownerName: String
    var recordType: String
    var archiveData: Data
    var updatedAt: Date

    init(
        key: String,
        recordName: String,
        zoneName: String,
        ownerName: String,
        recordType: String,
        archiveData: Data,
        updatedAt: Date = Date()
    ) {
        self.key = key
        self.recordName = recordName
        self.zoneName = zoneName
        self.ownerName = ownerName
        self.recordType = recordType
        self.archiveData = archiveData
        self.updatedAt = updatedAt
    }
}

@Model
final class CloudSyncStateCache {
    @Attribute(.unique) var scopeRaw: Int
    var serializationData: Data
    var updatedAt: Date

    init(scopeRaw: Int, serializationData: Data, updatedAt: Date = Date()) {
        self.scopeRaw = scopeRaw
        self.serializationData = serializationData
        self.updatedAt = updatedAt
    }
}
