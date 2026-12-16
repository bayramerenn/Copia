import CryptoKit
import Foundation

/// The plaintext of a locked item's escrow copy.
nonisolated struct EscrowPayload: Codable, Sendable {
    /// The item's text content.
    var textContent: String?
    /// The item's preview text.
    var previewText: String?
    /// The item's blob bytes (image, RTF/HTML), if it has a blob.
    var blobData: Data?
    /// The blob's original file extension, if it has a blob.
    var blobExtension: String?
}

/// Manages the backup escrow key, which lets backups include locked items
/// without Touch ID.
///
/// When an item is locked, a second copy of its content (the "escrow copy") is
/// sealed to the escrow public key; sealing needs no secret, so locking still
/// never prompts. The escrow private key is stored only encrypted with the
/// backup password, so the escrow copies are exactly as strong as the backup
/// file itself. Backups carry the escrow copies and the password-wrapped private
/// key as they are; only restoring (with the password) opens them.
///
/// Files in Application Support/Copia: `escrow-public` (X9.63 public key) and
/// `escrow-private` (the private key in the password-encrypted backup format).
nonisolated enum BackupEscrow {
    /// File holding the escrow public key.
    private static var publicKeyURL: URL? {
        try? AppDatabase.supportDirectory().appendingPathComponent("escrow-public")
    }

    /// File holding the password-wrapped escrow private key.
    private static var wrappedKeyURL: URL? {
        try? AppDatabase.supportDirectory().appendingPathComponent("escrow-private")
    }

    /// Whether an escrow key pair exists on this Mac.
    static var isConfigured: Bool { publicKey() != nil && wrappedPrivateKey() != nil }

    /// Returns the escrow public key, if configured.
    /// - Returns: The public key, or `nil` when no escrow key exists.
    static func publicKey() -> P256.KeyAgreement.PublicKey? {
        guard let url = publicKeyURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? P256.KeyAgreement.PublicKey(x963Representation: data)
    }

    /// Returns the password-wrapped escrow private key, as stored on disk.
    /// - Returns: The wrapped key, or `nil` when no escrow key exists.
    static func wrappedPrivateKey() -> Data? {
        guard let url = wrappedKeyURL else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Creates a new escrow key pair and stores it, wrapped with the password.
    /// Existing escrow copies become unreadable, so call it only when none exist
    /// or right after clearing them.
    /// - Parameter password: The backup password that wraps the private key.
    /// - Throws: An error if the key cannot be wrapped or written.
    static func create(password: String) throws {
        try store(P256.KeyAgreement.PrivateKey(), password: password)
    }

    /// Re-wraps the escrow private key with a new password; escrow copies stay valid.
    /// - Parameters:
    ///   - oldPassword: The password the key is wrapped with now.
    ///   - newPassword: The new backup password.
    /// - Throws: `BackupError.wrongPassword` if `oldPassword` does not open the key,
    ///   or an error if it cannot be written.
    static func rewrap(oldPassword: String, newPassword: String) throws {
        guard let wrapped = wrappedPrivateKey() else { throw BackupError.malformedFile }
        try store(privateKey(fromWrapped: wrapped, password: oldPassword), password: newPassword)
    }

    /// Adopts an escrow key from a backup (used when restoring on a new Mac), so
    /// items re-locked here keep the same escrow key and later backups stay
    /// restorable with the same password.
    /// - Parameters:
    ///   - wrapped: The password-wrapped private key from the backup.
    ///   - password: The backup password.
    /// - Throws: `BackupError.wrongPassword` if the password does not open the key,
    ///   or an error if it cannot be written.
    static func adopt(wrapped: Data, password: String) throws {
        try store(privateKey(fromWrapped: wrapped, password: password), password: password)
    }

    /// Deletes the escrow key pair.
    static func remove() {
        for url in [publicKeyURL, wrappedKeyURL].compactMap({ $0 }) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Unwraps the escrow private key.
    /// - Parameters:
    ///   - wrapped: The wrapped key, in the backup file format.
    ///   - password: The backup password.
    /// - Returns: The escrow private key.
    /// - Throws: `BackupError.wrongPassword` or `BackupError.malformedFile`.
    static func privateKey(fromWrapped wrapped: Data, password: String) throws -> P256.KeyAgreement.PrivateKey {
        let raw = try BackupService.decrypt(wrapped, password: password)
        do {
            return try P256.KeyAgreement.PrivateKey(rawRepresentation: raw)
        } catch {
            throw BackupError.malformedFile
        }
    }

    /// Seals a locked item's content to the escrow public key. Never prompts.
    /// - Parameter payload: The item's plaintext content.
    /// - Returns: The escrow copy, or `nil` when no escrow key is configured.
    /// - Throws: An encoding or encryption error.
    static func seal(_ payload: EscrowPayload) throws -> Data? {
        guard let recipient = publicKey() else { return nil }
        return try SecureVault.seal(JSONEncoder().encode(payload), to: recipient)
    }

    /// Opens an escrow copy.
    /// - Parameters:
    ///   - escrow: The escrow copy.
    ///   - privateKey: The unwrapped escrow private key.
    /// - Returns: The item's plaintext content.
    /// - Throws: A vault or decoding error.
    static func open(_ escrow: Data, with privateKey: P256.KeyAgreement.PrivateKey) throws -> EscrowPayload {
        try JSONDecoder().decode(EscrowPayload.self, from: SecureVault.open(escrow, with: privateKey))
    }

    /// Writes the public key and the password-wrapped private key (0600).
    /// - Parameters:
    ///   - privateKey: The escrow private key.
    ///   - password: The backup password that wraps it.
    /// - Throws: An error if wrapping or writing fails.
    private static func store(_ privateKey: P256.KeyAgreement.PrivateKey, password: String) throws {
        guard let publicKeyURL, let wrappedKeyURL else { throw CocoaError(.fileWriteUnknown) }
        let wrapped = try BackupService.encrypt(privateKey.rawRepresentation, password: password)
        for (data, url) in [(wrapped, wrappedKeyURL), (privateKey.publicKey.x963Representation, publicKeyURL)] {
            try data.write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
    }
}
