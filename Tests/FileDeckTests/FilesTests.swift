import XCTest
@testable import FileDeck

final class FilesTests: XCTestCase {
    private var root: URL!
    private var folder: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        folder = root.appendingPathComponent("Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

    @discardableResult
    private func file(_ name: String, in base: URL? = nil) throws -> URL {
        let url = (base ?? root).appendingPathComponent(name)
        try Data(name.utf8).write(to: url)
        return url
    }

    func testListingAndSearch() throws {
        try file(".private")
        try file("file10.txt")
        try file("file2.txt")
        try file("FilePlan.md", in: folder)
        let listing = try Listing.read(root, hidden: false)
        XCTAssertEqual(Ordering.name.ordered(listing.items, reversed: false).map(\.name), ["Inbox", "file2.txt", "file10.txt"])
        XCTAssertEqual(try Listing.read(root, hidden: true).items.count, 4)
        XCTAssertEqual(try Listing.read(root, hidden: false, query: "plan", area: .deep).items.map(\.name), ["FilePlan.md"])
    }

    func testSearchContentSkipsLinkedFiles() throws {
        let item = try file("notes.txt", in: folder)
        try Data("A short sentence about pears.".utf8).write(to: item)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("alias.txt"), withDestinationURL: item)
        let results = try Listing.read(root, hidden: false, query: "PEARS", area: .contents)
        XCTAssertEqual(results.items.count, 1)
        XCTAssertEqual(results.items.first?.excerpt, "A short sentence about pears.")
    }

    func testNeverOverwritesAndUndoMovesOnlySuccesses() throws {
        let a = try file("a"), b = try file("b")
        let operations = Change.transfer([a, b], into: folder, move: true)
        let occupied = try file("a", in: folder)
        let moved = BatchResult.run(operations)
        XCTAssertEqual(moved.completed, 1)
        XCTAssertEqual(moved.errors.count, 1)
        XCTAssertNotNil(Stamp(a))
        XCTAssertNotNil(Stamp(occupied))
        XCTAssertNil(Stamp(b))
        XCTAssertEqual(BatchResult.run(moved.undo).completed, 1)
        XCTAssertNotNil(Stamp(b))
    }

    func testCopyPreservesExistingAndGuardsEditedFile() throws {
        let original = try file("one.md")
        let result = BatchResult.run(Change.transfer([original], into: root, move: false))
        XCTAssertEqual(result.completed, 1)
        let duplicate = root.appendingPathComponent("one 2.md")
        XCTAssertEqual(try Data(contentsOf: original), try Data(contentsOf: duplicate))
        try Data("edited".utf8).write(to: duplicate)
        XCTAssertEqual(BatchResult.run(result.undo).errors.count, 1)
        XCTAssertNotNil(Stamp(duplicate))
    }

    func testSafeNamesAndRecursion() throws {
        for name in ["", ".", "..", "/tmp", "a/b", "a\0b"] { XCTAssertThrowsError(try root.child(named: name)) }
        XCTAssertEqual(BatchResult.run(Change.transfer([root], into: folder, move: false)).completed, 0)
        let one = try file("a.txt"), two = try file("b.txt")
        XCTAssertThrowsError(try Change.rename([one, two], find: "a", replacement: "b"))
        let rename = try Change.rename([one, two], find: "", replacement: "New ")
        XCTAssertEqual(BatchResult.run(rename).completed, 2)
    }

    func testOrganizeSkipsRecentIncompleteAndDirectoriesAndUndoes() throws {
        let pdf = try file("note.pdf")
        try file("note.part")
        let items = try Listing.read(root, hidden: false).items
        XCTAssertTrue(Change.organize(items).isEmpty)
        let plan = Change.organize(items, now: Date().addingTimeInterval(300))
        XCTAssertEqual(plan.count, 1)
        let result = BatchResult.run(plan)
        XCTAssertEqual(result.completed, 1, "\(result.errors)")
        XCTAssertNil(Stamp(pdf))
        XCTAssertEqual(BatchResult.run(result.undo).errors, [])
        XCTAssertNotNil(Stamp(pdf))
        XCTAssertNil(Stamp(root.appendingPathComponent("PDFs")))
    }

    func testTidyRejectsLinkedDestination() throws {
        let pdf = try file("note.pdf")
        let changes = Change.organize([Entry(pdf)], now: Date().addingTimeInterval(300))
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("PDFs"), withDestinationURL: folder)
        XCTAssertEqual(BatchResult.run(changes).errors.count, 1)
        XCTAssertNotNil(Stamp(pdf))
        XCTAssertNil(Stamp(folder.appendingPathComponent(pdf.title)))
    }
}
