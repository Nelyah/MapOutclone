import Foundation

extension OfflineManager {
    /// Adds a region directly for testing purposes.
    /// This bypasses the actual download process.
    /// Internal method accessible via @testable import.
    func addRegionForTesting(_ region: OfflineRegion) {
        applyRegionForTesting(region)
    }

    /// Clears all regions for testing purposes.
    /// Internal method accessible via @testable import.
    func clearRegionsForTesting() {
        applyClearRegionsForTesting()
    }

    /// Factory method to create an OfflineManager with pre-populated regions for testing.
    ///
    /// Accepts optional dependencies for full test isolation. When nil,
    /// uses production defaults (file-based repos, shared network blocker).
    /// For hermetic tests, pass mocks explicitly.
    ///
    /// - Parameters:
    ///   - regions: Pre-populated regions to add after initialization.
    ///   - regionRepository: Repository for region persistence. Defaults to file-based.
    ///   - trailRepository: Repository for trail data. Defaults to file-based.
    ///   - networkPolicy: Network blocking policy. Defaults to shared blocker.
    ///   - styleManager: Style manager instance. Defaults to a new instance.
    /// - Returns: Configured OfflineManager for testing.
    static func createForTesting(
        regions: [OfflineRegion],
        regionRepository: OfflineRegionRepository? = nil,
        trailRepository: TrailRepository? = nil,
        networkPolicy: NetworkBlockingPolicy? = nil,
        styleManager: MapStyleManager? = nil
    ) -> OfflineManager {
        let manager = OfflineManager(
            regionRepository: regionRepository,
            trailRepository: trailRepository,
            networkPolicy: networkPolicy,
            styleManager: styleManager ?? MapStyleManager()
        )
        // Drop any synced regions from shared offline storage so test fixtures
        // are fully deterministic and controlled by the provided `regions`.
        manager.clearRegionsForTesting()
        for region in regions {
            manager.addRegionForTesting(region)
        }
        return manager
    }
}
