import Foundation
import SwiftData

@Model
final class ActivityMember {
    var id: UUID
    var activityID: UUID
    var userID: String?
    var displayName: String
    var roleRaw: String
    var invitationStatusRaw: String
    var joinedAt: Date?
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        activityID: UUID,
        userID: String? = nil,
        displayName: String,
        role: MemberRole = .member,
        invitationStatus: InvitationStatus = .localDraft,
        joinedAt: Date? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.activityID = activityID
        self.userID = userID
        self.displayName = displayName
        self.roleRaw = role.rawValue
        self.invitationStatusRaw = invitationStatus.rawValue
        self.joinedAt = joinedAt
        self.updatedAt = updatedAt
    }

    var role: MemberRole {
        get { MemberRole(rawValue: roleRaw) ?? .member }
        set { roleRaw = newValue.rawValue }
    }

    var invitationStatus: InvitationStatus {
        get { InvitationStatus(rawValue: invitationStatusRaw) ?? .localDraft }
        set { invitationStatusRaw = newValue.rawValue }
    }
}

@Model
final class ManagedProfile {
    var id: UUID
    var activityID: UUID
    var name: String
    var kindRaw: String
    var managerMemberID: UUID
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        activityID: UUID,
        name: String,
        kind: ManagedProfileKind,
        managerMemberID: UUID,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.activityID = activityID
        self.name = name
        self.kindRaw = kind.rawValue
        self.managerMemberID = managerMemberID
        self.note = note
        self.createdAt = createdAt
    }

    var kind: ManagedProfileKind {
        get { ManagedProfileKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }
}
