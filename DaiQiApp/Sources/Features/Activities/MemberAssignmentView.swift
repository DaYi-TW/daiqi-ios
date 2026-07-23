import SwiftData
import SwiftUI
@preconcurrency import CloudKit

struct MemberAssignmentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var members: [ActivityMember]
    @Query private var profiles: [ManagedProfile]
    @Query private var items: [PackingItem]
    @State private var showsAddMember = false
    @State private var showsAddProfile = false
    @State private var assignmentItem: PackingItem?
    @State private var errorMessage: String?
    @State private var sharingController: UICloudSharingController?
    @State private var isPreparingShare = false

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _members = Query(
            filter: #Predicate<ActivityMember> { $0.activityID == activityID },
            sort: [SortDescriptor(\ActivityMember.updatedAt)]
        )
        _profiles = Query(filter: #Predicate<ManagedProfile> { $0.activityID == activityID })
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
    }

    private var currentMember: ActivityMember? {
        members.first { $0.userID == "local-user" }
    }

    var body: some View {
        List {
            Section {
                ForEach(members) { member in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(member.displayName)
                            Text(member.role == .leader
                                 ? "領隊"
                                 : member.invitationStatus == .localDraft ? "尚未送出邀請" : "已加入")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if member.userID == "local-user" {
                            Text("你")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color.daiQiGreen)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if member.role != .leader {
                            Button(role: .destructive) {
                                removeMember(member)
                            } label: {
                                Label("移除", systemImage: "person.fill.xmark")
                            }
                        }
                    }
                }

                Button("新增待邀請成員", systemImage: "person.badge.plus") {
                    showsAddMember = true
                }
                Button("透過 iCloud 邀請成員", systemImage: "person.2.wave.2") {
                    Task { await prepareCloudShare() }
                }
                .disabled(isPreparingShare)
            } header: {
                DaiQiSectionTitle("活動成員", detail: "\(members.count) 人")
            } footer: {
                Text("可先建立分工名稱，再透過 iCloud 私人分享送出唯讀／可編輯邀請。")
            }

            Section {
                if profiles.isEmpty {
                    Text("可加入小孩、寵物或車輛，讓大人代為管理相關物品。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(profiles) { profile in
                        HStack {
                            Label(profile.name, systemImage: profileIcon(profile.kind))
                            Spacer()
                            Text(profile.kind.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                removeProfile(profile)
                            } label: {
                                Label("移除", systemImage: "trash")
                            }
                        }
                    }
                }

                Button("新增代管對象", systemImage: "figure.and.child.holdinghands") {
                    showsAddProfile = true
                }
                .disabled(currentMember == nil)
            } header: {
                DaiQiSectionTitle("代管對象", detail: "\(profiles.count) 個")
            }

            Section {
                NavigationLink {
                    VerificationCenterView(activity: activity)
                } label: {
                    let count = items.filter { $0.status == .waitingForVerification }.count
                    LabeledContent("複核中心", value: count == 0 ? "目前沒有等待項目" : "\(count) 件等待中")
                }
            }

            Section {
                ForEach(items) { item in
                    Button {
                        assignmentItem = item
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .foregroundStyle(Color.daiQiInk)
                                Text(ownerName(for: item))
                                    .font(.caption)
                                    .foregroundStyle(item.ownerMemberID == nil ? Color.daiQiAmber : Color.secondary)
                            }
                            Spacer()
                            Image(systemName: "person.crop.circle.badge.checkmark")
                                .foregroundStyle(Color.daiQiGreen)
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                DaiQiSectionTitle("物品負責人", detail: "\(items.count) 件")
            }
        }
        .navigationTitle("分工與複核")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsAddMember) {
            AddMemberView { name in addMember(name) }
        }
        .sheet(isPresented: $showsAddProfile) {
            AddManagedProfileView(members: members) { name, kind, managerID in
                addProfile(name: name, kind: kind, managerID: managerID)
            }
        }
        .sheet(item: $assignmentItem) { item in
            AssignmentTargetView(item: item, members: members) { member in
                assign(item, to: member)
            }
        }
        .sheet(isPresented: Binding(
            get: { sharingController != nil },
            set: { if !$0 { sharingController = nil } }
        )) {
            if let sharingController {
                CloudSharingControllerHost(controller: sharingController)
            }
        }
        .alert("無法更新分工", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func ownerName(for item: PackingItem) -> String {
        guard let ownerID = item.ownerMemberID,
              let owner = members.first(where: { $0.id == ownerID }) else {
            return "尚未指派"
        }
        return "負責人：\(owner.displayName)"
    }

    private func prepareCloudShare() async {
        isPreparingShare = true
        defer { isPreparingShare = false }
        await appState.syncNow()
        do {
            sharingController = try await appState.services.sharing.makeSharingController(
                activityID: activity.id,
                title: activity.title
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addMember(_ name: String) {
        perform { repository in
            _ = try repository.addDraftMember(to: activity, displayName: name, actorID: "local-user")
        }
    }

    private func removeMember(_ member: ActivityMember) {
        perform { repository in try repository.removeMember(member, actorID: "local-user") }
    }

    private func assign(_ item: PackingItem, to member: ActivityMember) {
        perform { repository in try repository.assign(item, to: member, actorID: "local-user") }
    }

    private func addProfile(name: String, kind: ManagedProfileKind, managerID: UUID) {
        perform { repository in
            _ = try repository.addManagedProfile(
                to: activity,
                name: name,
                kind: kind,
                managerMemberID: managerID,
                actorID: "local-user"
            )
        }
    }

    private func removeProfile(_ profile: ManagedProfile) {
        perform { repository in try repository.removeManagedProfile(profile, actorID: "local-user") }
    }

    private func perform(_ operation: (LocalActivityRepository) throws -> Void) {
        do {
            try operation(LocalActivityRepository(context: modelContext))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func profileIcon(_ kind: ManagedProfileKind) -> String {
        switch kind {
        case .child: "figure.and.child.holdinghands"
        case .pet: "pawprint"
        case .vehicle: "car"
        case .familyMember: "person.2"
        case .custom: "person.crop.circle"
        }
    }
}

private struct CloudSharingControllerHost: UIViewControllerRepresentable {
    let controller: UICloudSharingController

    func makeUIViewController(context: Context) -> UICloudSharingController {
        controller
    }

    func updateUIViewController(
        _ uiViewController: UICloudSharingController,
        context: Context
    ) {}
}

private struct AddMemberView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (String) -> Void
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("成員名稱", text: $name)
                Text("這個名稱用於分工顯示；儲存後可回到上一頁透過 iCloud 私人分享送出邀請。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("新增成員")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        onSave(name)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct AddManagedProfileView: View {
    @Environment(\.dismiss) private var dismiss
    let members: [ActivityMember]
    let onSave: (String, ManagedProfileKind, UUID) -> Void
    @State private var name = ""
    @State private var kind: ManagedProfileKind = .child
    @State private var managerID: UUID

    init(
        members: [ActivityMember],
        onSave: @escaping (String, ManagedProfileKind, UUID) -> Void
    ) {
        self.members = members
        self.onSave = onSave
        _managerID = State(initialValue: members.first?.id ?? UUID())
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("名稱", text: $name)
                Picker("類型", selection: $kind) {
                    ForEach(ManagedProfileKind.allCases) { Text($0.title).tag($0) }
                }
                Picker("代管負責人", selection: $managerID) {
                    ForEach(members) { Text($0.displayName).tag($0.id) }
                }
            }
            .navigationTitle("新增代管對象")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        onSave(name, kind, managerID)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || members.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct AssignmentTargetView: View {
    @Environment(\.dismiss) private var dismiss
    let item: PackingItem
    let members: [ActivityMember]
    let onAssign: (ActivityMember) -> Void

    var body: some View {
        NavigationStack {
            List(members) { member in
                Button {
                    onAssign(member)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(member.displayName)
                            Text(member.role == .leader ? "領隊" : "成員")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if item.ownerMemberID == member.id {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.daiQiGreen)
                        }
                    }
                }
                .foregroundStyle(Color.daiQiInk)
            }
            .navigationTitle("指派「\(item.name)」")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
