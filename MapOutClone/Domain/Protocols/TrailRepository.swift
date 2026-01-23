import Foundation

/// Repository protocol for persisting cached trail data.
///
/// Trails are stored per offline region, allowing independent management
/// of trail data for each downloaded area. This follows the Repository
/// pattern from Clean Architecture, similar to OfflineRegionRepository.
///
/// Storage location: Documents/trails/{regionId}/trails.json
protocol TrailRepository {
    /// Loads cached trails for a region.
    ///
    /// - Parameter regionId: The UUID of the offline region.
    /// - Returns: Array of cached trails, or empty array if none exist.
    /// - Throws: If reading fails due to file corruption or I/O error.
    func loadTrails(for regionId: UUID) throws -> [CachedTrail]

    /// Saves trails for a region, overwriting any existing data.
    ///
    /// - Parameters:
    ///   - trails: The trails to save.
    ///   - regionId: The UUID of the offline region.
    /// - Throws: If encoding or writing fails.
    func saveTrails(_ trails: [CachedTrail], for regionId: UUID) throws

    /// Deletes trail data for a region.
    ///
    /// - Parameter regionId: The UUID of the offline region.
    /// - Throws: If deletion fails (not thrown if region doesn't exist).
    func deleteTrails(for regionId: UUID) throws
}
