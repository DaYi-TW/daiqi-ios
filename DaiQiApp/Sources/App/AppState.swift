import AuthenticationServices
import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    struct Route: Equatable, Sendable {
        enum Destination: String, Sendable {
            case activity
            case departureCheck
        }

        let activityID: UUID
        let destination: Destination
    }

    enum AuthenticationState: Equatable {
        case signedOut
        case signedIn(userIdentifier: String, displayName: String)
        case failed(message: String)
    }

    var authentication: AuthenticationState = .signedOut
    var subscriptionTier: SubscriptionTier = .free {
        didSet { persistPreferencesIfReady() }
    }
    var usesHistoryForRecommendations = true {
        didSet { persistPreferencesIfReady() }
    }
    var hidesItemNamesOnLockScreen = false {
        didSet { persistPreferencesIfReady() }
    }
    var syncMessage = "尚未開始同步"
    var hasRestoredSession = false
    var pendingRoute: Route?

    let services: ServiceContainer
    private let credentialStore: any AppleCredentialStoring
    private let credentialStateChecker: any AppleCredentialStateChecking
    private var isRestoringPreferences = false

    init(
        services: ServiceContainer = .live,
        credentialStore: any AppleCredentialStoring = KeychainAppleCredentialStore(),
        credentialStateChecker: any AppleCredentialStateChecking = SystemAppleCredentialStateChecker()
    ) {
        self.services = services
        self.credentialStore = credentialStore
        self.credentialStateChecker = credentialStateChecker
    }

    var isSignedIn: Bool {
        if case .signedIn = authentication { return true }
        return false
    }

    var displayName: String {
        if case .signedIn(_, let displayName) = authentication {
            return displayName
        }
        return ""
    }

    var appleUserIdentifier: String? {
        if case .signedIn(let identifier, _) = authentication {
            return identifier
        }
        return nil
    }

    func configureAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
    }

    func handleAppleSignIn(_ result: Result<ASAuthorization, any Error>) {
        hasRestoredSession = true
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                authentication = .failed(message: "無法讀取 Apple 登入憑證。")
                return
            }
            let components = credential.fullName
            let name = PersonNameComponentsFormatter.localizedString(
                from: components ?? PersonNameComponents(),
                style: .default,
                options: []
            )
            let storedCredential = StoredAppleCredential(
                userIdentifier: credential.user,
                displayName: name.isEmpty ? "使用者" : name
            )
            do {
                try credentialStore.save(storedCredential)
                authentication = .signedIn(
                    userIdentifier: storedCredential.userIdentifier,
                    displayName: storedCredential.displayName
                )
            } catch {
                authentication = .failed(message: error.localizedDescription)
            }
        case .failure(let error):
            authentication = .failed(message: error.localizedDescription)
        }
    }

    func restoreAppleSignIn() async {
        guard !hasRestoredSession else { return }
        defer { hasRestoredSession = true }
        do {
            guard let credential = try credentialStore.load() else {
                authentication = .signedOut
                return
            }
            switch await credentialStateChecker.validity(for: credential.userIdentifier) {
            case .authorized, .transferred:
                authentication = .signedIn(
                    userIdentifier: credential.userIdentifier,
                    displayName: credential.displayName
                )
            case .revoked, .notFound:
                try credentialStore.delete()
                authentication = .signedOut
            case .unknown:
                authentication = .failed(message: "暫時無法驗證 Apple 登入狀態，請稍後重試。")
            }
        } catch {
            authentication = .failed(message: error.localizedDescription)
        }
    }

    func signOutThisDevice() {
        try? credentialStore.delete()
        authentication = .signedOut
    }

    func restorePreferences() async {
        isRestoringPreferences = true
        do {
            guard let saved = try await services.preferences.load() else {
                isRestoringPreferences = false
                persistPreferencesIfReady()
                return
            }
            usesHistoryForRecommendations = saved.usesHistoryForRecommendations
            hidesItemNamesOnLockScreen = saved.hidesItemNamesOnLockScreen
            subscriptionTier = saved.subscriptionTier
            isRestoringPreferences = false
        } catch {
            isRestoringPreferences = false
            syncMessage = "偏好讀取失敗：\(error.localizedDescription)"
        }
    }

    func syncNow() async {
        guard isSignedIn else { return }
        syncMessage = "正在與 iCloud 同步…"
        await services.sync.start()
        do {
            try await services.sync.requestSync()
            syncMessage = "iCloud 已同步"
        } catch {
            syncMessage = "同步稍後重試：\(error.localizedDescription)"
        }
    }

    func openNotification(userInfo: [AnyHashable: Any]) {
        guard let rawActivityID = userInfo["activityID"] as? String,
              let activityID = UUID(uuidString: rawActivityID) else { return }
        let destination = (userInfo["route"] as? String) == "departure-check"
            ? Route.Destination.departureCheck
            : .activity
        pendingRoute = Route(activityID: activityID, destination: destination)
    }

    private func persistPreferencesIfReady() {
        guard hasRestoredSession, !isRestoringPreferences else { return }
        let userIdentifier: String?
        if case .signedIn(let identifier, _) = authentication {
            userIdentifier = identifier
        } else {
            userIdentifier = nil
        }
        let snapshot = UserPreferenceSnapshot(
            displayName: displayName,
            appleUserIdentifier: userIdentifier,
            usesHistoryForRecommendations: usesHistoryForRecommendations,
            hidesItemNamesOnLockScreen: hidesItemNamesOnLockScreen,
            subscriptionTier: subscriptionTier
        )
        Task {
            try? await services.preferences.save(snapshot)
        }
    }
}

extension Notification.Name {
    static let daiQiRouteRequested = Notification.Name("DaiQiRouteRequested")
}
