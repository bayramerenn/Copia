import CryptoKit
import Foundation
import XCTest
@testable import Copia

/// Tests for the password-based backup file format (`BackupService.encrypt` /
/// `decrypt`): PBKDF2-HMAC-SHA256 key derivation plus AES-GCM with the header
/// authenticated. Pure functions: no files, keychain or Secure Enclave.
final class BackupCryptoTests: XCTestCase {
    /// The password used by most tests.
    private let password = "correct horse battery staple"
    /// Length of the file header: magic (8) + salt (16) + iteration count (4).
    private let headerLength = 28

    /// Asserts that decrypting fails with the expected backup error.
    /// - Parameters:
    ///   - data: The file contents to decrypt.
    ///   - password: The password to try.
    ///   - expected: The error `decrypt` must throw.
    ///   - line: The calling line, for failure reporting.
    private func assertDecryptFails(_ data: Data, password: String, with expected: BackupError,
                                    line: UInt = #line) {
        XCTAssertThrowsError(try BackupService.decrypt(data, password: password), line: line) { error in
            XCTAssertEqual(error as? BackupError, expected, line: line)
        }
    }

    /// Encrypting then decrypting with the same password returns the plaintext;
    /// the file starts with the magic and stores 600,000 PBKDF2 iterations.
    /// - Throws: An error if encryption or decryption fails.
    func testRoundTripRestoresPlaintext() throws {
        let plaintext = Data("{\"items\":[\"şifre ✓\"]}".utf8)
        let file = try BackupService.encrypt(plaintext, password: password)

        XCTAssertEqual(file.prefix(8), Data("COPIABK1".utf8))
        let rounds = file.subdata(in: 24..<28).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        XCTAssertEqual(rounds, 600_000)
        // Header + 12-byte nonce + ciphertext + 16-byte tag.
        XCTAssertEqual(file.count, headerLength + 12 + plaintext.count + 16)
        XCTAssertNil(file.range(of: plaintext), "The plaintext must not appear in the file")

        XCTAssertEqual(try BackupService.decrypt(file, password: password), plaintext)
    }

    /// An empty plaintext and a non-ASCII password also round-trip.
    /// - Throws: An error if encryption or decryption fails.
    func testRoundTripWithEmptyPlaintextAndUnicodePassword() throws {
        let unicodePassword = "ğüşiöç 🔐"
        let file = try BackupService.encrypt(Data(), password: unicodePassword)
        XCTAssertEqual(try BackupService.decrypt(file, password: unicodePassword), Data())
    }

    /// Each encryption uses a fresh random salt and nonce, so equal inputs give
    /// different files.
    /// - Throws: An error if encryption fails.
    func testEncryptionIsRandomized() throws {
        let plaintext = Data("same".utf8)
        let first = try BackupService.encrypt(plaintext, password: password)
        let second = try BackupService.encrypt(plaintext, password: password)
        XCTAssertNotEqual(first.subdata(in: 8..<24), second.subdata(in: 8..<24), "salt")
        XCTAssertNotEqual(first, second)
    }

    /// A wrong password fails with `.wrongPassword`.
    /// - Throws: An error if encryption fails.
    func testWrongPasswordFails() throws {
        let file = try BackupService.encrypt(Data("secret".utf8), password: password)
        assertDecryptFails(file, password: "wrong", with: .wrongPassword)
        assertDecryptFails(file, password: "", with: .wrongPassword)
    }

    /// Tampering with the ciphertext, tag or authenticated header (salt) is
    /// detected like a wrong password.
    /// - Throws: An error if encryption fails.
    func testTamperingIsDetected() throws {
        let file = try BackupService.encrypt(Data("secret payload".utf8), password: password)
        for index in [headerLength + 13, file.count - 1, 10] {
            var tampered = file
            tampered[index] ^= 0x01
            assertDecryptFails(tampered, password: password, with: .wrongPassword)
        }
    }

    /// Files that are empty, truncated, not a Copia backup or carry an absurd
    /// iteration count fail cleanly with `.malformedFile`.
    /// - Throws: An error if encryption fails.
    func testMalformedFilesFailCleanly() throws {
        let file = try BackupService.encrypt(Data("secret".utf8), password: password)

        assertDecryptFails(Data(), password: password, with: .malformedFile)
        assertDecryptFails(file.prefix(headerLength), password: password, with: .malformedFile)
        assertDecryptFails(file.prefix(headerLength + 27), password: password, with: .malformedFile)
        assertDecryptFails(Data("not a backup at all, just some text bytes!!".utf8),
                           password: password, with: .malformedFile)

        var badMagic = file
        badMagic[0] = UInt8(ascii: "X")
        assertDecryptFails(badMagic, password: password, with: .malformedFile)

        // Zero rounds and more than the 50,000,000 cap are refused before any key
        // derivation, so a crafted file cannot make the app spin.
        for rounds: UInt32 in [0, 50_000_001, .max] {
            var crafted = file
            withUnsafeBytes(of: rounds.bigEndian) { crafted.replaceSubrange(24..<28, with: $0) }
            assertDecryptFails(crafted, password: password, with: .malformedFile)
        }
    }

    /// A slice of a larger buffer (non-zero start index) still decrypts, because
    /// `decrypt` rebases indices.
    /// - Throws: An error if encryption or decryption fails.
    func testDecryptAcceptsDataSlices() throws {
        let file = try BackupService.encrypt(Data("slice".utf8), password: password)
        let padded = Data([0xFF, 0xFF, 0xFF]) + file
        let slice = padded[3...]
        XCTAssertEqual(try BackupService.decrypt(slice, password: password), Data("slice".utf8))
    }

    /// The thinning rule keeps every backup of the last 24 hours and, before
    /// that, the newest backup of each of the seven most recent days; files not
    /// named like a backup are never deleted.
    func testBackupsToDeleteKeepsRecentAndOnePerDay() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let now = formatter.date(from: "20261220-120000")!
        /// Builds a backup file name for a time some hours before `now`.
        /// - Parameter hours: How many hours before `now` the backup was made.
        /// - Returns: The backup file name.
        func name(hoursAgo hours: Double) -> String {
            "Copia-\(formatter.string(from: now.addingTimeInterval(-hours * 3600))).copiabackup"
        }

        let recent = [name(hoursAgo: 1), name(hoursAgo: 7), name(hoursAgo: 23)]
        // Two backups on each of nine older days (day 2 ... day 10 ago, at noon and 6:00).
        var olderNewest: [String] = []
        var olderEarlier: [String] = []
        for day in 2...10 {
            olderNewest.append(name(hoursAgo: Double(day * 24)))
            olderEarlier.append(name(hoursAgo: Double(day * 24 + 6)))
        }
        let foreign = ["notes.txt", "Copia-garbage.copiabackup"]
        let all = recent + olderNewest + olderEarlier + foreign

        let deleted = Set(BackupService.backupsToDelete(among: all.shuffled(), now: now))

        XCTAssertTrue(deleted.isDisjoint(with: recent))
        XCTAssertTrue(deleted.isDisjoint(with: foreign))
        XCTAssertTrue(deleted.isSuperset(of: olderEarlier))
        XCTAssertTrue(deleted.isDisjoint(with: olderNewest.prefix(7)))
        XCTAssertTrue(deleted.isSuperset(of: olderNewest.suffix(2)))
        XCTAssertEqual(deleted.count, olderEarlier.count + 2)
    }
}
