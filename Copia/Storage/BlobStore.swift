import Foundation

/// Stores image/file payloads on disk under Application Support/Copia/blobs/.
/// Only the relative path is kept in the database.
nonisolated struct BlobStore {
    /// Absolute URL of the directory where blob files are written.
    private let blobsDirectory: URL

    /// Resolves (creating if needed) the blobs directory on disk.
    /// - Throws: An error if the support or blobs directory cannot be created.
    init() throws {
        blobsDirectory = try AppDatabase.supportDirectory()
            .appendingPathComponent("blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobsDirectory, withIntermediateDirectories: true)
    }

    /// Writes the data to disk and returns a relative path of the form "blobs/<uuid>.<ext>".
    /// - Parameters:
    ///   - data: The raw payload to persist.
    ///   - fileExtension: The file extension (without the dot) for the stored file.
    /// - Returns: The relative path to the written file, to be stored in the database.
    /// - Throws: An error if the file cannot be written.
    func save(_ data: Data, fileExtension: String) throws -> String {
        let name = UUID().uuidString + "." + fileExtension
        try data.write(to: blobsDirectory.appendingPathComponent(name))
        return "blobs/" + name
    }

    /// Builds an absolute URL from a stored relative path.
    /// - Parameter relativePath: A relative path previously returned by `save(_:fileExtension:)`.
    /// - Returns: The absolute URL, or `nil` if the support directory cannot be resolved.
    static func absoluteURL(for relativePath: String) -> URL? {
        try? AppDatabase.supportDirectory().appendingPathComponent(relativePath)
    }
}
