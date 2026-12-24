import XCTest
@testable import Framewise

final class PhotoStoreTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func save(_ store: PhotoStore, _ text: String, at seconds: Double) async throws -> PhotoRecord {
        try await store.save(Data(text.utf8), fileExtension: "heic", capturedAt: Date(timeIntervalSince1970: seconds),
                             lens: "1×", usedFrontCamera: false, coachNote: "Good framing")
    }

    func testSavedPhotoSurvivesRelaunchUnchanged() async throws {
        let saved = try await save(PhotoStore(folder: folder), "pixels", at: 100)
        let reopened = PhotoStore(folder: folder)
        let all = try await reopened.all()
        XCTAssertEqual(all, [saved])
        XCTAssertEqual(try Data(contentsOf: reopened.url(for: saved)), Data("pixels".utf8))
    }

    func testNewestFirst() async throws {
        let store = PhotoStore(folder: folder)
        let old = try await save(store, "a", at: 100)
        let new = try await save(store, "b", at: 200)
        let all = try await store.all()
        XCTAssertEqual(all.map(\.id), [new.id, old.id])
    }

    func testDeleteRemovesOnlyThatPhoto() async throws {
        let store = PhotoStore(folder: folder)
        let first = try await save(store, "a", at: 100)
        let second = try await save(store, "b", at: 200)
        try await store.delete(first)
        let all = try await store.all()
        XCTAssertEqual(all.map(\.id), [second.id])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.url(for: first).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.url(for: second).path))
    }

    func testDamagedIndexDoesNotLosePhotos() async throws {
        let saved = try await save(PhotoStore(folder: folder), "pixels", at: 100)
        try Data("not json".utf8).write(to: folder.appendingPathComponent("index.json"))
        let recovered = try await PhotoStore(folder: folder).all()
        XCTAssertEqual(recovered.map(\.id), [saved.id])
    }
}
