import Foundation

/// In-memory repository for testing purposes.
///
/// This implementation stores regions in memory only, with no persistence.
/// Useful for unit tests where you want isolation from file system state.
final class InMemoryOfflineRegionRepository: OfflineRegionRepository {
    /// In-memory storage of regions.
    private var storedRegions: [OfflineRegion] = []

    /// Creates an empty in-memory repository.
    init() {}

    /// Creates an in-memory repository pre-populated with regions.
    ///
    /// - Parameter initialRegions: Regions to start with.
    init(initialRegions: [OfflineRegion]) {
        storedRegions = initialRegions
    }

    // MARK: - OfflineRegionRepository

    func loadRegions() throws -> [OfflineRegion] {
        storedRegions
    }

    func saveRegions(_ regions: [OfflineRegion]) throws {
        storedRegions = regions
    }

    func clearAll() throws {
        storedRegions.removeAll()
    }
}
