import Foundation

/// Abstracts file system operations for testability.
protocol FileManaging {
    /// Returns true if a file exists at the given path.
    func fileExists(atPath path: String) -> Bool

    /// Creates a directory at the specified URL.
    func createDirectory(
        at url: URL,
        withIntermediateDirectories: Bool,
        attributes: [FileAttributeKey: Any]?
    ) throws

    /// Removes the item at the specified URL.
    func removeItem(at url: URL) throws

    /// The temporary directory for the current user.
    var temporaryDirectory: URL { get }

    /// Returns URLs for the specified directory in the specified domains.
    func urls(
        for directory: FileManager.SearchPathDirectory,
        in domainMask: FileManager.SearchPathDomainMask
    ) -> [URL]
}

extension FileManager: FileManaging {}
