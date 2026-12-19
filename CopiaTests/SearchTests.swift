import Foundation
import GRDB
import XCTest
@testable import Copia

/// Tests for `ClipRepository.search` and `countSearch`: FTS5 prefix search, the
/// LIKE fallback for queries FTS cannot index, filters, and locked items.
/// Uses an in-memory database only.
final class SearchTests: XCTestCase {
    /// The database queue behind the repository, used to simulate locked rows.
    private var queue: DatabaseQueue!
    /// The repository under test.
    private var repository: ClipRepository!

    /// Fills a fresh in-memory database with a fixed set of items.
    /// - Throws: A database error.
    override func setUpWithError() throws {
        try super.setUpWithError()
        queue = try TestSupport.makeMigratedQueue()
        repository = ClipRepository(queue: queue)
        let work = try repository.createBoard(name: "Work", colorHex: "3F84F2")
        let home = try repository.createBoard(name: "Home", colorHex: "4DC766")
        let base = Date(timeIntervalSince1970: 100_000)
        let items = [
            TestSupport.makeItem(id: "keycloak", text: "Keycloak admin console", appId: "com.apple.Safari",
                                 appName: "Safari", boardId: work.id, createdAt: base),
            TestSupport.makeItem(id: "url", kind: .url, text: "https://example.com/login", appId: "com.apple.Safari",
                                 appName: "Safari", createdAt: base.addingTimeInterval(1)),
            TestSupport.makeItem(id: "percent", text: "100% done_now", appId: "com.apple.Notes",
                                 appName: "Notes", boardId: home.id, createdAt: base.addingTimeInterval(2)),
            TestSupport.makeItem(id: "plain", text: "plain words here", appId: "com.apple.Notes",
                                 appName: "Notes", createdAt: base.addingTimeInterval(3)),
            TestSupport.makeItem(id: "titled", text: "10.0.0.12", appId: "com.apple.Terminal",
                                 appName: "Terminal", isPinned: true, title: "Client A DB host",
                                 createdAt: base.addingTimeInterval(4)),
            TestSupport.makeItem(id: "turkish", text: "Şifre değişikliği", appId: "com.apple.Notes",
                                 appName: "Notes", createdAt: base.addingTimeInterval(5)),
        ]
        for item in items { try repository.insertRestored(item: item) }
        workBoardId = work.id
        homeBoardId = home.id
    }

    /// The id of the "Work" board.
    private var workBoardId = ""
    /// The id of the "Home" board.
    private var homeBoardId = ""

    /// Runs a search and returns the matching ids, checking `countSearch` agrees.
    /// - Parameters:
    ///   - query: The search text.
    ///   - kinds: Kind filter.
    ///   - appIds: Source app filter.
    ///   - boardIds: Board filter.
    ///   - boardId: Selected board.
    ///   - line: The calling line, for failure reporting.
    /// - Returns: The ids of the results, in result order.
    /// - Throws: A database error.
    private func ids(_ query: String, kinds: Set<ClipKind> = [], appIds: Set<String> = [],
                     boardIds: Set<String> = [], boardId: String? = nil, line: UInt = #line) throws -> [String] {
        let results = try repository.search(query, limit: 50, boardId: boardId, kinds: kinds,
                                            appIds: appIds, boardIds: boardIds).map(\.id)
        let count = try repository.countSearch(query, boardId: boardId, kinds: kinds,
                                               appIds: appIds, boardIds: boardIds)
        XCTAssertEqual(count, results.count, "countSearch disagrees for \(query)", line: line)
        return results
    }

    /// FTS5 matches word prefixes case-insensitively across content, title and
    /// source app name, and every word of the query must match.
    /// - Throws: A database error.
    func testPrefixSearchAcrossColumns() throws {
        XCTAssertEqual(try ids("keyc"), ["keycloak"])
        XCTAssertEqual(try ids("KEYCLOAK ADM"), ["keycloak"])
        XCTAssertEqual(try ids("keycloak missing"), [])
        XCTAssertEqual(try ids("client db"), ["titled"], "Titles are searchable")
        XCTAssertEqual(try ids("terminal"), ["titled"], "Source app names are searchable")
        XCTAssertEqual(try ids("safari"), ["url", "keycloak"], "Ordered by last use")
        XCTAssertEqual(try ids("exam"), ["url"])
        XCTAssertEqual(try ids("değiş"), ["turkish"])
    }

    /// Results put pinned items first, then the most recently used; paging works.
    /// - Throws: A database error.
    func testResultOrderAndPaging() throws {
        XCTAssertEqual(try ids("notes"), ["turkish", "plain", "percent"])
        try repository.setPinned(itemId: "percent", isPinned: true)
        XCTAssertEqual(try ids("notes"), ["percent", "turkish", "plain"])
        XCTAssertEqual(try repository.search("notes", limit: 1, offset: 1).map(\.id), ["turkish"])
    }

    /// Queries without indexable word characters fall back to a literal,
    /// case-insensitive substring match; `%`, `_` and `\` are matched literally.
    /// - Throws: A database error.
    func testLikeFallbackForPunctuationQueries() throws {
        XCTAssertEqual(try ids("://"), ["url"])
        XCTAssertEqual(try ids("%"), ["percent"], "% must not act as a wildcard")
        XCTAssertEqual(try ids("_"), ["percent"], "_ must not act as a wildcard")
        XCTAssertEqual(try ids("\\"), [])
        XCTAssertEqual(try ids("..."), [])
        XCTAssertEqual(try ids("://", kinds: [.text]), [])
    }

    /// Kind, app and board filters narrow results in SQL, for both FTS and LIKE searches.
    /// - Throws: A database error.
    func testFilters() throws {
        XCTAssertEqual(try ids("safari", kinds: [.url]), ["url"])
        XCTAssertEqual(try ids("safari", kinds: [.text, .url]), ["url", "keycloak"])
        XCTAssertEqual(try ids("notes", appIds: ["com.apple.Safari"]), [])
        XCTAssertEqual(try ids("notes", appIds: ["com.apple.Notes"]).count, 3)
        XCTAssertEqual(try ids("safari", boardId: workBoardId), ["keycloak"])
        XCTAssertEqual(try ids("notes", boardIds: [homeBoardId, workBoardId]), ["percent"])
        XCTAssertEqual(try ids("%", boardId: homeBoardId), ["percent"])
        XCTAssertEqual(try ids("%", boardId: workBoardId), [])
    }

    /// A locked item's content is cleared from the plaintext columns, so neither
    /// FTS nor the LIKE fallback finds it by content; its (unencrypted) title
    /// stays searchable by design.
    /// - Throws: A database error.
    func testLockedItemsAreNotFoundByContent() throws {
        XCTAssertEqual(try ids("keycloak"), ["keycloak"])
        try queue.write { db in
            // The same column changes `ClipRepository.lock` makes (without the vault).
            try db.execute(sql: """
                UPDATE clipItem SET isLocked = 1, secret = X'00', textContent = NULL,
                       previewText = NULL, title = 'Vault entry' WHERE id IN ('keycloak', 'url')
                """)
        }
        XCTAssertEqual(try ids("keycloak"), [])
        XCTAssertEqual(try ids("admin"), [])
        XCTAssertEqual(try ids("://"), [])
        XCTAssertEqual(try ids("exam"), [])
        XCTAssertEqual(Set(try ids("vault")), ["keycloak", "url"])
    }
}
