import CryptoKit
import Foundation
import XCTest
@testable import Copia

/// Tests for the backup escrow copies of locked items. Uses software P-256 keys
/// and the isolated support folder only; never the keychain or Secure Enclave.
final class BackupEscrowTests: IsolatedTestCase {
    /// The backup password used by the tests.
    private let password = "escrow-password"

    /// A sample escrow payload with text and blob bytes.
    private let payload = EscrowPayload(textContent: "db-password-123", previewText: "db-password-123",
                                        blobData: Data([0x89, 0x50, 0x4E, 0x47]), blobExtension: "png")

    /// Asserts two escrow payloads carry the same content.
    /// - Parameters:
    ///   - lhs: The first payload.
    ///   - rhs: The second payload.
    ///   - line: The calling line, for failure reporting.
    private func assertSameContent(_ lhs: EscrowPayload, _ rhs: EscrowPayload, line: UInt = #line) {
        XCTAssertEqual(lhs.textContent, rhs.textContent, line: line)
        XCTAssertEqual(lhs.previewText, rhs.previewText, line: line)
        XCTAssertEqual(lhs.blobData, rhs.blobData, line: line)
        XCTAssertEqual(lhs.blobExtension, rhs.blobExtension, line: line)
    }

    /// A payload sealed to a public key opens with the private key recovered from
    /// its password-wrapped form, without any file or keychain.
    /// - Throws: An error if sealing, wrapping or opening fails.
    func testSealAndOpenWithPasswordWrappedKey() throws {
        let key = P256.KeyAgreement.PrivateKey()
        let wrapped = try BackupService.encrypt(key.rawRepresentation, password: password)
        let sealed = try SecureVault.seal(JSONEncoder().encode(payload), to: key.publicKey)

        let unwrapped = try BackupEscrow.privateKey(fromWrapped: wrapped, password: password)
        XCTAssertEqual(unwrapped.rawRepresentation, key.rawRepresentation)
        assertSameContent(try BackupEscrow.open(sealed, with: unwrapped), payload)
    }

    /// The wrapped key does not open with a wrong password, an escrow copy does not
    /// open with another key, and a wrapped blob that is not a key is malformed.
    /// - Throws: An error if a setup step fails.
    func testWrongPasswordWrongKeyAndMalformedKeyFail() throws {
        let key = P256.KeyAgreement.PrivateKey()
        let wrapped = try BackupService.encrypt(key.rawRepresentation, password: password)
        XCTAssertThrowsError(try BackupEscrow.privateKey(fromWrapped: wrapped, password: "nope")) {
            XCTAssertEqual($0 as? BackupError, .wrongPassword)
        }

        let sealed = try SecureVault.seal(JSONEncoder().encode(payload), to: key.publicKey)
        XCTAssertThrowsError(try BackupEscrow.open(sealed, with: P256.KeyAgreement.PrivateKey()))

        var truncated = sealed
        truncated.removeLast(20)
        XCTAssertThrowsError(try BackupEscrow.open(truncated, with: key))
        XCTAssertThrowsError(try SecureVault.open(Data([1, 2, 3]), with: key)) {
            XCTAssertEqual($0 as? SecureVaultError, .malformedCiphertext)
        }

        let notAKey = try BackupService.encrypt(Data("short".utf8), password: password)
        XCTAssertThrowsError(try BackupEscrow.privateKey(fromWrapped: notAKey, password: password)) {
            XCTAssertEqual($0 as? BackupError, .malformedFile)
        }
    }

    /// The file-backed key pair (in the isolated support folder): created keys are
    /// stored 0600, seal and open round-trip, re-wrapping with a new password
    /// keeps old escrow copies readable, and removing the keys disables sealing.
    /// - Throws: An error if a key operation fails.
    func testStoredEscrowKeyLifecycle() throws {
        XCTAssertFalse(BackupEscrow.isConfigured)
        XCTAssertNil(try BackupEscrow.seal(payload), "No key: nothing is sealed")

        try BackupEscrow.create(password: password)
        XCTAssertTrue(BackupEscrow.isConfigured)
        let support = try AppDatabase.supportDirectory()
        for name in ["escrow-public", "escrow-private"] {
            let attributes = try FileManager.default.attributesOfItem(
                atPath: support.appendingPathComponent(name).path)
            XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600, name)
        }

        let sealed = try XCTUnwrap(BackupEscrow.seal(payload))
        let wrapped = try XCTUnwrap(BackupEscrow.wrappedPrivateKey())
        let key = try BackupEscrow.privateKey(fromWrapped: wrapped, password: password)
        assertSameContent(try BackupEscrow.open(sealed, with: key), payload)

        XCTAssertThrowsError(try BackupEscrow.rewrap(oldPassword: "wrong", newPassword: "x")) {
            XCTAssertEqual($0 as? BackupError, .wrongPassword)
        }
        try BackupEscrow.rewrap(oldPassword: password, newPassword: "new-password")
        let rewrapped = try XCTUnwrap(BackupEscrow.wrappedPrivateKey())
        XCTAssertThrowsError(try BackupEscrow.privateKey(fromWrapped: rewrapped, password: password))
        let sameKey = try BackupEscrow.privateKey(fromWrapped: rewrapped, password: "new-password")
        assertSameContent(try BackupEscrow.open(sealed, with: sameKey), payload)

        BackupEscrow.remove()
        XCTAssertFalse(BackupEscrow.isConfigured)
        XCTAssertNil(try BackupEscrow.seal(payload))
    }

    /// Adopting a wrapped key from a backup installs the same key pair, so escrow
    /// copies sealed on the other Mac open with this Mac's stored key.
    /// - Throws: An error if a key operation fails.
    func testAdoptInstallsTheBackupsKey() throws {
        let key = P256.KeyAgreement.PrivateKey()
        let wrapped = try BackupService.encrypt(key.rawRepresentation, password: password)
        XCTAssertThrowsError(try BackupEscrow.adopt(wrapped: wrapped, password: "wrong"))
        XCTAssertFalse(BackupEscrow.isConfigured)

        try BackupEscrow.adopt(wrapped: wrapped, password: password)
        XCTAssertEqual(BackupEscrow.publicKey()?.x963Representation, key.publicKey.x963Representation)
        let sealedHere = try XCTUnwrap(BackupEscrow.seal(payload))
        assertSameContent(try BackupEscrow.open(sealedHere, with: key), payload)
    }
}
