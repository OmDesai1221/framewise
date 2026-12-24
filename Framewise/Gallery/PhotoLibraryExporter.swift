import Foundation
import Photos

/// Copies a photo into the Photos app. Asks only for permission to add, never to read the library.
enum PhotoLibraryExporter {
    enum ExportError: LocalizedError {
        case notAllowed

        var errorDescription: String? {
            "Framewise isn't allowed to add to Photos. You can change this in Settings > Privacy & Security > Photos."
        }
    }

    static func add(_ file: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw ExportError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: file, options: nil)
        }
    }
}
