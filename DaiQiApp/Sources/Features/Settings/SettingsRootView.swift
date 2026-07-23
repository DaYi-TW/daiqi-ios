import AuthenticationServices
import SwiftUI

struct SettingsRootView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        AccountSettingsView()
                    } label: {
                        SettingsLabel(
                            title: "Apple 帳號",
                            detail: appState.displayName.isEmpty ? "已登入" : appState.displayName
                        )
                    }

                    NavigationLink {
                        SubscriptionSettingsView()
                    } label: {
                        SettingsLabel(
                            title: "訂閱方案",
                            detail: appState.subscriptionTier == .full ? "完整功能" : "免費版"
                        )
                    }
                } header: {
                    Text("帳號與方案")
                }

                Section {
                    NavigationLink {
                        PrivacySettingsView()
                    } label: {
                        SettingsLabel(
                            title: "隱私與資料控制",
                            detail: "個人化、通知、匯出與刪除"
                        )
                    }

                    LabeledContent("iCloud 同步", value: appState.syncMessage)
                    Button("立即同步", systemImage: "arrow.triangle.2.circlepath") {
                        Task { await appState.syncNow() }
                    }
                } header: {
                    Text("你的資料")
                }

                Section {
                    Text("目的地、同行者、物品與歷史紀錄，不會用於廣告定向。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("設定")
        }
    }
}

private struct SettingsLabel: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct AccountSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var showsSignOutConfirmation = false

    var body: some View {
        List {
            Section {
                LabeledContent("顯示名稱", value: appState.displayName)
                LabeledContent("登入方式", value: "使用 Apple 登入")
                LabeledContent("活動預設", value: "私人・僅限受邀")
            }

            Section {
                Button("登出這支裝置", role: .destructive) {
                    showsSignOutConfirmation = true
                }
            }
        }
        .navigationTitle("Apple 帳號")
        .confirmationDialog(
            "登出這支裝置？",
            isPresented: $showsSignOutConfirmation,
            titleVisibility: .visible
        ) {
            Button("確認登出", role: .destructive) {
                appState.signOutThisDevice()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("其他裝置不會被登出；正式版會先處理尚未同步的變更。")
        }
    }
}

private struct SubscriptionSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var summary: SubscriptionSummary?
    @State private var offers: [SubscriptionSummary] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                LabeledContent("目前方案", value: summary?.displayName ?? "讀取中")
                LabeledContent("價格", value: summary?.displayPrice ?? "由 App Store 顯示")
            } header: {
                Text("App Store 狀態")
            } footer: {
                Text("產品尚未定價前不在 App 內寫死金額；正式內容以 StoreKit 回傳為準。")
            }

            Section("完整功能") {
                Text("不限活動、WeatherKit 情境建議、完整智慧建議、旅後學習與團體範本。")
                Text("受邀成員即使沒有訂閱，也能完成分工、裝載、複核與出發安全流程。")
            }

            if summary?.tier != .full {
                Section("選擇方案") {
                    if offers.isEmpty && !isLoading {
                        Text("尚未從 App Store 取得可購買方案。請確認產品 ID 與 App Store Connect 設定。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(offers, id: \.productIdentifier) { offer in
                        Button {
                            guard let productIdentifier = offer.productIdentifier else { return }
                            Task { await purchase(productIdentifier) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(offer.displayName)
                                    Text("由 App Store 安全付款")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(offer.displayPrice ?? "查看價格")
                                    .font(.body.weight(.semibold))
                            }
                        }
                        .disabled(isLoading)
                    }
                }
            }

            Section {
                Button("恢復購買") {
                    Task { await restore() }
                }
                .disabled(isLoading)
            }
        }
        .navigationTitle("訂閱方案")
        .task { await load() }
        .alert("無法處理訂閱", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let current = appState.services.subscriptions.currentSubscription()
            async let available = appState.services.subscriptions.availableSubscriptions()
            summary = try await current
            offers = try await available
            if let summary { appState.subscriptionTier = summary.tier }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func purchase(_ productIdentifier: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            summary = try await appState.services.subscriptions.purchase(
                productIdentifier: productIdentifier
            )
            if let summary { appState.subscriptionTier = summary.tier }
        } catch let error as StoreKitServiceError where error == .userCancelled {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restore() async {
        isLoading = true
        defer { isLoading = false }
        do {
            summary = try await appState.services.subscriptions.restorePurchases()
            if let summary { appState.subscriptionTier = summary.tier }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PrivacySettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var errorMessage: String?
    @State private var showsDeleteHistory = false
    @State private var exportURL: URL?

    var body: some View {
        @Bindable var appState = appState

        List {
            Section {
                Toggle(
                    "使用歷史活動改善建議",
                    isOn: $appState.usesHistoryForRecommendations
                )
                Toggle(
                    "隱藏鎖定畫面物品名稱",
                    isOn: $appState.hidesItemNamesOnLockScreen
                )
                LabeledContent("Foundation Models", value: "最小上下文・裝置端優先")
            } header: {
                Text("智慧與通知")
            }

            Section("資料控制") {
                Button("匯出我的資料") {
                    Task { await exportData() }
                }

                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("分享已匯出的 JSON 檔案", systemImage: "square.and.arrow.up")
                    }
                }

                Button("刪除歷史活動與學習資料", role: .destructive) {
                    showsDeleteHistory = true
                }

                NavigationLink {
                    DeleteAccountView()
                } label: {
                    Text("刪除帳號")
                }
            }
        }
        .navigationTitle("隱私與資料")
        .confirmationDialog(
            "刪除歷史與學習資料？",
            isPresented: $showsDeleteHistory,
            titleVisibility: .visible
        ) {
            Button("確認刪除", role: .destructive) {
                Task { await deleteHistory() }
            }
            Button("保留資料", role: .cancel) {}
        } message: {
            Text("進行中活動不受影響；這個動作無法復原。")
        }
        .alert("資料操作尚未完成", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func exportData() async {
        do {
            exportURL = try await appState.services.dataExporter.export(
                selection: [.account, .activities, .historyAndTemplates]
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteHistory() async {
        do {
            try await appState.services.accountDeletion.deleteHistoryAndLearning()
            appState.usesHistoryForRecommendations = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct DeleteAccountView: View {
    @Environment(AppState.self) private var appState
    @State private var phrase = ""
    @State private var isDeleting = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                Text("這台裝置的活動、歷史、範本與偏好會移除；你建立的私人活動也會從 iCloud 刪除。")
                    .foregroundStyle(Color.daiQiRisk)
                Text("刪除帳號不等於取消 App Store 訂閱；仍需前往 App Store 管理續訂。")
            }

            Section("輸入「刪除帳號」以繼續") {
                TextField("刪除帳號", text: $phrase)
                if phrase == "刪除帳號" {
                    SignInWithAppleButton(
                        .continue,
                        onRequest: appState.configureAppleRequest,
                        onCompletion: handleReauthentication
                    )
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 50)
                    .disabled(isDeleting)
                }
                if isDeleting {
                    ProgressView("正在刪除本機與待同步資料…")
                }
            }
        }
        .navigationTitle("刪除帳號")
        .alert("無法刪除帳號", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func handleReauthentication(_ result: Result<ASAuthorization, any Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  credential.user == appState.appleUserIdentifier,
                  let token = credential.identityToken,
                  !token.isEmpty else {
                errorMessage = "Apple 重新驗證沒有回傳可用憑證。"
                return
            }
            Task { await deleteAccount(token: token) }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func deleteAccount(token: Data) async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await appState.services.accountDeletion.deleteAccount(
                reauthenticationToken: token
            )
            appState.signOutThisDevice()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
