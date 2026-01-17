import Foundation

/// Mock file manager for testing without real file system access.
///
/// Uses a unique subdirectory of the system temp directory so file
/// writes succeed while still allowing test verification.
final class MockFileManager: FileManaging {
    /// Paths that are considered to exist.
    var existingPaths: Set<String> = []

    /// Files that have been "written" (tracked by path).
    var writtenFiles: [String: Data] = [:]

    /// Directories that have been created.
    var createdDirectories: [URL] = []

    /// Items that have been removed.
    var removedItems: [URL] = []

    /// Unique test directory for this mock instance.
    private let testDirectory: URL

    /// Custom temporary directory URL for testing.
    var mockTemporaryDirectory: URL {
        testDirectory.appendingPathComponent("tmp")
    }

    /// Custom cache directory URL for testing.
    var mockCacheDirectory: URL {
        testDirectory.appendingPathComponent("caches")
    }

    init() {
        // Create a unique directory for this test instance
        testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockFileManager-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(
            at: testDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    deinit {
        // Clean up test directory
        try? FileManager.default.removeItem(at: testDirectory)
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func createDirectory(
        at url: URL,
        withIntermediateDirectories createIntermediates: Bool,
        attributes: [FileAttributeKey: Any]?
    ) throws {
        createdDirectories.append(url)
        // Actually create the directory so file writes succeed
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: createIntermediates,
            attributes: attributes
        )
    }

    func removeItem(at url: URL) throws {
        removedItems.append(url)
        existingPaths.remove(url.path)
    }

    var temporaryDirectory: URL {
        mockTemporaryDirectory
    }

    func urls(
        for directory: FileManager.SearchPathDirectory,
        in _: FileManager.SearchPathDomainMask
    ) -> [URL] {
        switch directory {
        case .cachesDirectory:
            [mockCacheDirectory]
        default:
            []
        }
    }
}
