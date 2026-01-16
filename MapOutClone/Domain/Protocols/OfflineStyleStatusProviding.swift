import Foundation

/// Provides explicit availability information for the cached offline style.
protocol OfflineStyleStatusProviding {
    /// Returns the current status of the offline style file.
    func offlineStyleStatus() -> OfflineStyleStatus
    /// Regenerates the offline style and returns the new file URL.
    func regenerateOfflineStyle() throws -> URL
}
