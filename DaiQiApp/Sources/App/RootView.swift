import AuthenticationServices
import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if !appState.hasRestoredSession {
                ProgressView("正在還原登入狀態…")
                    .task { await appState.restoreAppleSignIn() }
            } else if appState.isSignedIn {
                RootTabView()
            } else {
                SignInGateView()
            }
        }
        .background(Color.daiQiPaper.ignoresSafeArea())
        .onReceive(NotificationCenter.default.publisher(for: .daiQiRouteRequested)) { note in
            appState.openNotification(userInfo: note.userInfo ?? [:])
        }
        .task(id: appState.isSignedIn) {
            guard appState.isSignedIn else { return }
            await appState.restorePreferences()
            await appState.syncNow()
        }
    }
}

private struct SignInGateView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()

            Text("帶齊")
                .font(.system(size: 48, weight: .bold, design: .serif))
                .foregroundStyle(Color.daiQiDeepGreen)

            Text("讓該帶的東西，真的一起出發。")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Color.daiQiInk)

            Text("活動預設私人；只有你接受的同行邀請，才能看到活動內容與接收提醒。")
                .font(.body)
                .foregroundStyle(.secondary)

            if case .failed(let message) = appState.authentication {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(Color.daiQiRisk)
                    .accessibilityLabel("登入失敗：\(message)")
            }

            SignInWithAppleButton(
                .continue,
                onRequest: appState.configureAppleRequest,
                onCompletion: appState.handleAppleSignIn
            )
            .signInWithAppleButtonStyle(.black)
            .frame(height: 52)
            .accessibilityHint("使用 Apple 帳號建立或登入帶齊帳號")

            Text("「使用 Apple 登入」只負責 APP 帳號；多人分享另需可用的 iCloud 帳號。")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(28)
    }
}
