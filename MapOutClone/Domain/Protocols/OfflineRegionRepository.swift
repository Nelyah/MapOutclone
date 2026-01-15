import Foundation

/// Repository protocol for persisting offline region metadata.
///
/// Implementations handle the storage details (file-based, in-memory, etc.)
/// while consumers work with the abstract interface. This follows the
/// Repository pattern from Clean Architecture.
protocol OfflineRegionRepository {
    /// Loads all persisted regions.
    ///
    /// - Returns: Array of regions, or empty array if none exist.
    /// - Throws: If reading fails due to file corruption or I/O error.
    func loadRegions() throws -> [OfflineRegion]

    /// Persists the given regions, replacing any existing data.
    ///
    /// - Parameter regions: The regions to save.
    /// - Throws: If encoding or writing fails.
    func saveRegions(_ regions: [OfflineRegion]) throws

    /// Removes all persisted data.
    ///
    /// - Throws: If deletion fails.
    func clearAll() throws
}
