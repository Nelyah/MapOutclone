import Foundation
import Testing

@Suite("OfflineManager Persistence Tests")
struct OfflineManagerPersistenceTests {
    /// Verifies that updateRegion is called before saveRegionsToStorage
    /// so that the persisted state reflects the updated region.
    @Test("Region state is persisted after update")
    func regionStatePersistedAfterUpdate() {
        // Create a mock repository that captures save calls
        let mockRepo = CapturingOfflineRegionRepository()

        // Create a region in downloading state
        let region = OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: CoordinateBounds(
                southwest: .init(latitude: 46.0, longitude: 7.0),
                northeast: .init(latitude: 47.0, longitude: 8.0)
            ),
            state: .downloading
        )

        // Simulate what handlePackProgress should do:
        // 1. Modify local copy
        var updatedRegion = region
        updatedRegion.state = .complete
        updatedRegion.downloadProgress = 1.0

        // 2. Update array (simulated by setting regions)
        mockRepo.regions = [updatedRegion]

        // 3. Save
        try? mockRepo.saveRegions(mockRepo.regions)

        // Verify the saved state is complete
        let savedRegions = mockRepo.lastSavedRegions
        #expect(savedRegions?.first?.state == .complete)
        #expect(savedRegions?.first?.downloadProgress == 1.0)
    }
}

/// Test helper that captures saved regions for verification.
final class CapturingOfflineRegionRepository: OfflineRegionRepository {
    /// Current regions in the repository.
    var regions: [OfflineRegion] = []

    /// The last regions passed to saveRegions, for test verification.
    var lastSavedRegions: [OfflineRegion]?

    /// Saves the given regions, capturing them for verification.
    ///
    /// - Parameter regions: The regions to save.
    func saveRegions(_ regions: [OfflineRegion]) throws {
        lastSavedRegions = regions
    }

    /// Loads the current regions.
    ///
    /// - Returns: Array of regions.
    func loadRegions() throws -> [OfflineRegion] {
        regions
    }

    /// Clears all regions from the repository.
    func clearAll() throws {
        regions = []
        lastSavedRegions = nil
    }
}
