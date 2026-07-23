import Foundation
import Testing
@testable import DaiQi

@MainActor
struct AppStateSessionTests {
    @Test
    func authorizedCredentialRestoresSession() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let store = TestCredentialStore(credential: StoredAppleCredential(
            userIdentifier: "apple-user",
            displayName: "小林"
        ))
        let state = AppState(
            services: .live(modelContainer: container),
            credentialStore: store,
            credentialStateChecker: FixedCredentialChecker(validity: .authorized)
        )

        await state.restoreAppleSignIn()

        #expect(state.authentication == .signedIn(
            userIdentifier: "apple-user",
            displayName: "小林"
        ))
        #expect(state.hasRestoredSession)
    }

    @Test
    func revokedCredentialIsDeletedAndSignsOut() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let store = TestCredentialStore(credential: StoredAppleCredential(
            userIdentifier: "revoked-user",
            displayName: "已撤銷"
        ))
        let state = AppState(
            services: .live(modelContainer: container),
            credentialStore: store,
            credentialStateChecker: FixedCredentialChecker(validity: .revoked)
        )

        await state.restoreAppleSignIn()

        #expect(state.authentication == .signedOut)
        #expect(store.credential == nil)
    }
}

private final class TestCredentialStore: AppleCredentialStoring, @unchecked Sendable {
    var credential: StoredAppleCredential?

    init(credential: StoredAppleCredential?) {
        self.credential = credential
    }

    func load() throws -> StoredAppleCredential? { credential }
    func save(_ credential: StoredAppleCredential) throws { self.credential = credential }
    func delete() throws { credential = nil }
}

private struct FixedCredentialChecker: AppleCredentialStateChecking {
    let validity: AppleCredentialValidity

    func validity(for userIdentifier: String) async -> AppleCredentialValidity {
        validity
    }
}
