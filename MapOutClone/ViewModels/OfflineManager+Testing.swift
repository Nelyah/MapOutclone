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
    /// Internal method accessible via @testable import.
    static func createForTesting(regions: [OfflineRegion]) -> OfflineManager {
        let manager = OfflineManager(styleManager: MapStyleManager())
        for region in regions {
            manager.addRegionForTesting(region)
        }
        return manager
    }
}
