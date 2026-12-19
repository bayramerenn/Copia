import Foundation
import Security

/// Keeps the backup password in the login keychain so automatic backups can run
/// without asking for it. Stored as a generic password under the service
/// "<bundle id>.backup" and the account "backup-password".
nonisolated enum BackupPasswordStore {
    /// The keychain service name.
    private static let service = (Bundle.main.bundleIdentifier ?? "Copia") + ".backup"
    /// The keychain account name.
    private static let account = "backup-password"

    /// The query attributes identifying the stored password item.
    private static var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    /// Reads the saved backup password.
    /// - Returns: The password, or `nil` if none is saved or it cannot be read.
    static func load() -> String? {
        // The test host shares the real app's keychain items; never read them in tests.
        if AppDelegate.isRunningUnitTests { return nil }
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Saves (or replaces) the backup password.
    /// - Parameter password: The password to store.
    /// - Returns: `true` if the password was stored.
    @discardableResult
    static func save(_ password: String) -> Bool {
        // The test host shares the real app's keychain items; never overwrite them in tests.
        if AppDelegate.isRunningUnitTests { return false }
        let data = Data(password.utf8)
        let status = SecItemUpdate(baseQuery as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var query = baseQuery
        query[kSecValueData as String] = data
        query[kSecAttrLabel as String] = "Copia Backup Password"
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    /// Deletes the saved backup password, if any.
    static func delete() {
        // The test host shares the real app's keychain items; never delete them in tests.
        if AppDelegate.isRunningUnitTests { return }
        SecItemDelete(baseQuery as CFDictionary)
    }
}
