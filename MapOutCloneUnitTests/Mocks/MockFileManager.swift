import Foundation

/// Mock file manager for testing without real file system access.
final class MockFileManager: FileManaging {
    /// Paths that are considered to exist.
    var existingPaths: Set<String> = []

    /// Files that have been "written" (tracked by path).
    var writtenFiles: [String: Data] = [:]

    /// Directories that have been created.
    var createdDirectories: [URL] = []

    /// Items that have been removed.
    var removedItems: [URL] = []

    /// Custom temporary directory URL for testing.
    var mockTemporaryDirectory: URL = URL(fileURLWithPath: "/tmp/mock")

    /// Custom cache directory URL for testing.
    var mockCacheDirectory: URL = URL(fileURLWithPath: "/mock/caches")

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func createDirectory(
        at url: URL,
        withIntermediateDirectories: Bool,
        attributes: [FileAttributeKey: Any]?
    ) throws {
        createdDirectories.append(url)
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
        in domainMask: FileManager.SearchPathDomainMask
    ) -> [URL] {
        switch directory {
        case .cachesDirectory:
            return [mockCacheDirectory]
        default:
            return []
        }
    }
}
