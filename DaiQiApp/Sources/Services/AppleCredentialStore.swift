import AuthenticationServices
import Foundation
import Security

struct StoredAppleCredential: Codable, Sendable, Equatable {
    let userIdentifier: String
    let displayName: String
}

protocol AppleCredentialStoring: Sendable {
    func load() throws -> StoredAppleCredential?
    func save(_ credential: StoredAppleCredential) throws
    func delete() throws
}

enum AppleCredentialValidity: Sendable, Equatable {
    case authorized
    case revoked
    case transferred
    case notFound
    case unknown
}

protocol AppleCredentialStateChecking: Sendable {
    func validity(for userIdentifier: String) async -> AppleCredentialValidity
}

struct SystemAppleCredentialStateChecker: AppleCredentialStateChecking {
    func validity(for userIdentifier: String) async -> AppleCredentialValidity {
        await withCheckedContinuation { continuation in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID: userIdentifier) { state, _ in
                switch state {
                case .authorized: continuation.resume(returning: .authorized)
                case .revoked: continuation.resume(returning: .revoked)
                case .transferred: continuation.resume(returning: .transferred)
                case .notFound: continuation.resume(returning: .notFound)
                @unknown default: continuation.resume(returning: .unknown)
                }
            }
        }
    }
}

struct KeychainAppleCredentialStore: AppleCredentialStoring {
    private let service = "DaiQi.SignInWithApple"
    private let account = "primary-user"

    func load() throws -> StoredAppleCredential? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
        return try JSONDecoder().decode(StoredAppleCredential.self, from: data)
    }

    func save(_ credential: StoredAppleCredential) throws {
        let data = try JSONEncoder().encode(credential)
        let attributes = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            var query = baseQuery
            query[kSecValueData as String] = data
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(query as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainStoreError.unexpectedStatus(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainStoreError.unexpectedStatus(updateStatus)
        }
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

enum KeychainStoreError: LocalizedError {
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status): "Keychain 操作失敗（\(status)）。"
        }
    }
}
