import Foundation
import Observation

/// The photos taken in Framewise, as shown on screen.
@MainActor
@Observable
final class PhotoGallery {
    private(set) var photos: [PhotoRecord] = []
    var errorMessage: String?

    @ObservationIgnored private let store: PhotoStore

    init(store: PhotoStore) { self.store = store }

    func url(for photo: PhotoRecord) -> URL { store.url(for: photo) }

    func load() async {
        do { photos = try await store.all() } catch { errorMessage = "Your photos couldn't be loaded. \(error.localizedDescription)" }
    }

    @discardableResult
    func add(_ image: CapturedImage, lens: String?, usedFrontCamera: Bool, coachNote: String?) async throws -> PhotoRecord {
        let record = try await store.save(image.data, fileExtension: image.fileExtension, lens: lens,
                                          usedFrontCamera: usedFrontCamera, coachNote: coachNote)
        photos = try await store.all()
        return record
    }

    func delete(_ photo: PhotoRecord) async {
        do {
            try await store.delete(photo)
            photos = try await store.all()
        } catch {
            errorMessage = "The photo couldn't be deleted. \(error.localizedDescription)"
        }
    }
}
