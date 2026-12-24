import Foundation

struct PhotoRecord: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let fileName: String
    let capturedAt: Date
    /// For example "1×". Nil when the record was rebuilt from the file alone.
    var lens: String?
    var usedFrontCamera: Bool
    /// What the coach was saying when the shutter was pressed.
    var coachNote: String?
}

/// Stores captured photographs inside the app's own container.
/// Image files are written once and never modified, so the original is always preserved.
actor PhotoStore {
    private let folder: URL
    private var records: [PhotoRecord]?

    init(folder: URL) { self.folder = folder }

    static func inApplicationSupport() -> PhotoStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return PhotoStore(folder: base.appendingPathComponent("Photos", isDirectory: true))
    }

    private var indexURL: URL { folder.appendingPathComponent("index.json") }

    nonisolated func url(for record: PhotoRecord) -> URL { folder.appendingPathComponent(record.fileName) }

    /// Newest first.
    func all() throws -> [PhotoRecord] { try loaded().sorted { $0.capturedAt > $1.capturedAt } }

    @discardableResult
    func save(_ data: Data, fileExtension: String, capturedAt: Date = Date(), lens: String?,
              usedFrontCamera: Bool, coachNote: String?) throws -> PhotoRecord {
        var current = try loaded()
        let id = UUID()
        let record = PhotoRecord(id: id, fileName: "\(id.uuidString).\(fileExtension)", capturedAt: capturedAt,
                                 lens: lens, usedFrontCamera: usedFrontCamera, coachNote: coachNote)
        try data.write(to: url(for: record), options: .atomic)
        current.append(record)
        do {
            try commit(current)
        } catch {
            try? FileManager.default.removeItem(at: url(for: record))
            throw error
        }
        return record
    }

    func delete(_ record: PhotoRecord) throws {
        let remaining = try loaded().filter { $0.id != record.id }
        let file = url(for: record)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        try commit(remaining)
    }

    private func commit(_ updated: [PhotoRecord]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(updated).write(to: indexURL, options: .atomic)
        records = updated
    }

    private func loaded() throws -> [PhotoRecord] {
        if let records { return records }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var found: [PhotoRecord] = []
        if let data = try? Data(contentsOf: indexURL), let decoded = try? decoder.decode([PhotoRecord].self, from: data) {
            found = decoded
        }
        found = try reconciled(found)
        records = found
        return found
    }

    /// Drops records whose file is gone and recovers photos the index does not mention,
    /// so a damaged index never hides a photograph.
    private func reconciled(_ indexed: [PhotoRecord]) throws -> [PhotoRecord] {
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { ["heic", "jpg"].contains(($0 as NSString).pathExtension.lowercased()) }
        let present = Set(files)
        var result = indexed.filter { present.contains($0.fileName) }
        let known = Set(result.map(\.fileName))
        for file in files where !known.contains(file) {
            let path = folder.appendingPathComponent(file).path
            let attributes = try? FileManager.default.attributesOfItem(atPath: path)
            result.append(PhotoRecord(
                id: UUID(uuidString: (file as NSString).deletingPathExtension) ?? UUID(),
                fileName: file, capturedAt: attributes?[.modificationDate] as? Date ?? Date(),
                lens: nil, usedFrontCamera: false, coachNote: nil
            ))
        }
        return result
    }
}
