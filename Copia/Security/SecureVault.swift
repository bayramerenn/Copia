import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// Errors thrown by `SecureVault`.
nonisolated enum SecureVaultError: Error {
    /// The vault key could not be created, read, or used.
    case keyUnavailable
    /// The ciphertext is not in the format produced by `SecureVault.seal(_:)`.
    case malformedCiphertext
}

/// Encrypts locked clips so they can be read back only after the user
/// authenticates (Touch ID, or the login password as a fallback).
///
/// Uses envelope encryption with a P-256 key pair:
/// - Sealing needs only the public key, so items can be locked (for example when
///   dropped on a secure board) without prompting.
/// - Opening needs the private key. On Macs with a Secure Enclave the private
///   key lives in the enclave behind a `.userPresence` access control, so it
///   cannot be used — by this app or anything else — without authentication.
///   The file on disk is an enclave-wrapped handle that is useless on any other
///   machine. On Macs without a Secure Enclave the private key is kept in the
///   login keychain and access is gated by `SecuritySession` instead, which is
///   weaker: it protects against other apps, not against this app's process.
///
/// Ciphertext layout: `version (1 byte) | ephemeral public key (65 bytes, X9.63) | AES-GCM combined box`.
nonisolated final class SecureVault: Sendable {
    /// The format version written as the first byte of every ciphertext.
    private static let formatVersion: UInt8 = 1
    /// Length of an uncompressed X9.63 P-256 public key.
    private static let publicKeyLength = 65
    /// Context string mixed into key derivation so keys are bound to this use.
    private static let sharedInfo = Data("Copia.vault.v1".utf8)

    /// File holding the Secure Enclave key handle (enclave-wrapped, machine-bound).
    private let enclaveKeyURL: URL
    /// File holding the public key in X9.63 form.
    private let publicKeyURL: URL
    /// Keychain service under which the software fallback private key is stored.
    private let keychainService: String

    /// Creates a vault whose key files live in Application Support/Copia.
    /// - Throws: An error if the support directory cannot be located or created.
    init() throws {
        let dir = try AppDatabase.supportDirectory()
        enclaveKeyURL = dir.appendingPathComponent("vault-key")
        publicKeyURL = dir.appendingPathComponent("vault-public")
        keychainService = (Bundle.main.bundleIdentifier ?? "Copia") + ".vault"
    }

    /// Whether this Mac stores the vault key in the Secure Enclave.
    var usesSecureEnclave: Bool { SecureEnclave.isAvailable }

    // MARK: Sealing

    /// Encrypts data with the vault's public key. Never prompts the user.
    /// Creates the vault key pair on first use.
    /// - Parameter plaintext: The bytes to encrypt.
    /// - Returns: The ciphertext in the vault format.
    /// - Throws: `SecureVaultError.keyUnavailable` if the key pair cannot be created,
    ///   or a CryptoKit error if encryption fails.
    func seal(_ plaintext: Data) throws -> Data {
        try Self.seal(plaintext, to: publicKey())
    }

    /// Encrypts data for any P-256 recipient in the vault ciphertext format.
    /// Also used for the backup escrow copy of locked items.
    /// - Parameters:
    ///   - plaintext: The bytes to encrypt.
    ///   - recipient: The public key whose private half can open the result.
    /// - Returns: The ciphertext in the vault format.
    /// - Throws: A CryptoKit error if key agreement or encryption fails.
    static func seal(_ plaintext: Data, to recipient: P256.KeyAgreement.PublicKey) throws -> Data {
        let ephemeral = P256.KeyAgreement.PrivateKey()
        let shared = try ephemeral.sharedSecretFromKeyAgreement(with: recipient)
        let ephemeralPublic = ephemeral.publicKey.x963Representation
        let key = deriveKey(from: shared, ephemeralPublic: ephemeralPublic)
        guard let box = try AES.GCM.seal(plaintext, using: key).combined else {
            throw SecureVaultError.malformedCiphertext
        }
        var out = Data([formatVersion])
        out.append(ephemeralPublic)
        out.append(box)
        return out
    }

    /// Decrypts vault-format ciphertext with a software private key.
    /// Used for backup escrow copies; locked items use `open(_:context:)`.
    /// - Parameters:
    ///   - ciphertext: The bytes to decrypt.
    ///   - privateKey: The private key matching the recipient the data was sealed to.
    /// - Returns: The decrypted plaintext.
    /// - Throws: `SecureVaultError.malformedCiphertext` if the data is malformed,
    ///   or a CryptoKit error if authentication of the ciphertext fails.
    static func open(_ ciphertext: Data, with privateKey: P256.KeyAgreement.PrivateKey) throws -> Data {
        let (peer, ephemeralPublic, box) = try parse(ciphertext)
        let shared = try privateKey.sharedSecretFromKeyAgreement(with: peer)
        return try AES.GCM.open(box, using: deriveKey(from: shared, ephemeralPublic: ephemeralPublic))
    }

    /// Splits vault-format ciphertext into its parts.
    /// - Parameter ciphertext: The bytes to parse.
    /// - Returns: The sender's ephemeral public key, its X9.63 bytes, and the AES-GCM box.
    /// - Throws: `SecureVaultError.malformedCiphertext` if the data is malformed.
    private static func parse(_ ciphertext: Data) throws
        -> (P256.KeyAgreement.PublicKey, Data, AES.GCM.SealedBox) {
        let data = Data(ciphertext) // Rebase indices to 0.
        let headerLength = 1 + publicKeyLength
        guard data.count > headerLength, data.first == formatVersion else {
            throw SecureVaultError.malformedCiphertext
        }
        let ephemeralPublic = data.subdata(in: 1..<headerLength)
        let box = try AES.GCM.SealedBox(combined: data.subdata(in: headerLength..<data.count))
        let peer = try P256.KeyAgreement.PublicKey(x963Representation: ephemeralPublic)
        return (peer, ephemeralPublic, box)
    }

    /// Decrypts ciphertext produced by `seal(_:)`.
    /// - Parameters:
    ///   - ciphertext: The bytes to decrypt.
    ///   - context: An `LAContext` the user has already authenticated with. Passing it
    ///     lets the Secure Enclave key be used without a second prompt.
    /// - Returns: The decrypted plaintext.
    /// - Throws: `SecureVaultError` if the key is missing or the data is malformed,
    ///   or a CryptoKit error if authentication of the ciphertext fails.
    func open(_ ciphertext: Data, context: LAContext) throws -> Data {
        let headerLength = 1 + Self.publicKeyLength
        guard ciphertext.count > headerLength,
              ciphertext.first == Self.formatVersion else {
            throw SecureVaultError.malformedCiphertext
        }
        let ephemeralPublic = ciphertext.subdata(in: 1..<headerLength)
        let box = try AES.GCM.SealedBox(combined: ciphertext.subdata(in: headerLength..<ciphertext.count))
        let peer = try P256.KeyAgreement.PublicKey(x963Representation: ephemeralPublic)

        let shared: SharedSecret
        if usesSecureEnclave {
            guard let handle = try? Data(contentsOf: enclaveKeyURL) else {
                throw SecureVaultError.keyUnavailable
            }
            let privateKey = try SecureEnclave.P256.KeyAgreement.PrivateKey(
                dataRepresentation: handle, authenticationContext: context)
            shared = try privateKey.sharedSecretFromKeyAgreement(with: peer)
        } else {
            guard let raw = readSoftwareKey() else { throw SecureVaultError.keyUnavailable }
            let privateKey = try P256.KeyAgreement.PrivateKey(rawRepresentation: raw)
            shared = try privateKey.sharedSecretFromKeyAgreement(with: peer)
        }
        let key = Self.deriveKey(from: shared, ephemeralPublic: ephemeralPublic)
        return try AES.GCM.open(box, using: key)
    }

    // MARK: Key management

    /// Derives the AES-256 key for one message from the ECDH shared secret.
    /// - Parameters:
    ///   - shared: The ECDH shared secret.
    ///   - ephemeralPublic: The message's ephemeral public key, used as the HKDF salt.
    /// - Returns: A 256-bit symmetric key.
    private static func deriveKey(from shared: SharedSecret, ephemeralPublic: Data) -> SymmetricKey {
        shared.hkdfDerivedSymmetricKey(using: SHA256.self,
                                       salt: ephemeralPublic,
                                       sharedInfo: sharedInfo,
                                       outputByteCount: 32)
    }

    /// Returns the vault's public key, creating the key pair only on first use.
    ///
    /// A new key pair replaces the private key, which would leave every item locked
    /// so far unopenable. So when the public key file is missing or unreadable but
    /// a private key exists, the public key is derived from the private key (no
    /// prompt) and written back; if the private key exists but cannot be read, this
    /// throws instead of creating a new pair.
    /// - Returns: The P-256 public key used for sealing.
    /// - Throws: `SecureVaultError.keyUnavailable` if a private key exists but cannot
    ///   be read, or if a new key pair cannot be created.
    private func publicKey() throws -> P256.KeyAgreement.PublicKey {
        if let data = try? Data(contentsOf: publicKeyURL),
           let key = try? P256.KeyAgreement.PublicKey(x963Representation: data) {
            return key
        }
        if privateKeyExists {
            let key = try publicKeyFromPrivateKey()
            // Best effort: sealing works without the file, it is only a shortcut.
            try? Self.writeProtected(key.x963Representation, to: publicKeyURL)
            return key
        }
        return try createKeyPair()
    }

    /// Whether a vault private key is stored (enclave handle file or keychain item),
    /// whether or not it can currently be read.
    private var privateKeyExists: Bool {
        usesSecureEnclave
            ? FileManager.default.fileExists(atPath: enclaveKeyURL.path)
            : readSoftwareKey() != nil
    }

    /// Derives the public key from the stored private key. Never prompts: creating
    /// the enclave key object from its handle and reading its public half need no
    /// authentication; only key agreement does.
    /// - Returns: The vault's public key.
    /// - Throws: `SecureVaultError.keyUnavailable` if the private key cannot be read.
    private func publicKeyFromPrivateKey() throws -> P256.KeyAgreement.PublicKey {
        if usesSecureEnclave {
            guard let handle = try? Data(contentsOf: enclaveKeyURL),
                  let privateKey = try? SecureEnclave.P256.KeyAgreement.PrivateKey(
                      dataRepresentation: handle) else {
                throw SecureVaultError.keyUnavailable
            }
            return privateKey.publicKey
        }
        guard let raw = readSoftwareKey(),
              let privateKey = try? P256.KeyAgreement.PrivateKey(rawRepresentation: raw) else {
            throw SecureVaultError.keyUnavailable
        }
        return privateKey.publicKey
    }

    /// Creates a new key pair, stores the private half (enclave handle or keychain item)
    /// and the public half on disk, and returns the public key. Refuses to replace an
    /// existing private key.
    /// - Returns: The new public key.
    /// - Throws: `SecureVaultError.keyUnavailable` if a private key already exists or
    ///   the key cannot be created or stored.
    private func createKeyPair() throws -> P256.KeyAgreement.PublicKey {
        guard !privateKeyExists else { throw SecureVaultError.keyUnavailable }
        let publicKey: P256.KeyAgreement.PublicKey
        if usesSecureEnclave {
            var error: Unmanaged<CFError>?
            guard let access = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                [.privateKeyUsage, .userPresence],
                &error
            ) else {
                throw SecureVaultError.keyUnavailable
            }
            let privateKey = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
            try Self.writeProtected(privateKey.dataRepresentation, to: enclaveKeyURL)
            publicKey = privateKey.publicKey
        } else {
            let privateKey = P256.KeyAgreement.PrivateKey()
            guard storeSoftwareKey(privateKey.rawRepresentation) else {
                throw SecureVaultError.keyUnavailable
            }
            publicKey = privateKey.publicKey
        }
        try Self.writeProtected(publicKey.x963Representation, to: publicKeyURL)
        return publicKey
    }

    /// Writes data atomically and restricts the file to the current user (0600).
    /// - Parameters:
    ///   - data: The bytes to write.
    ///   - url: The destination file.
    /// - Throws: An error if the file cannot be written.
    private static func writeProtected(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// Stores the software fallback private key in the login keychain.
    /// - Parameter raw: The raw private key bytes.
    /// - Returns: `true` if the key was stored.
    private func storeSoftwareKey(_ raw: Data) -> Bool {
        // The test host shares the real app's keychain items; never replace the key in tests.
        if AppDelegate.isRunningUnitTests { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: "private-key",
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: raw,
        ]
        SecItemDelete(query as CFDictionary)
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    /// Reads the software fallback private key from the login keychain.
    /// - Returns: The raw private key bytes, or `nil` if not found.
    private func readSoftwareKey() -> Data? {
        // The test host shares the real app's keychain items; never read the key in tests.
        if AppDelegate.isRunningUnitTests { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: "private-key",
            kSecReturnData as String: true,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }
}
