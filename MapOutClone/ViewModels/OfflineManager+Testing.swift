#if UNIT_TESTS
    import Foundation

    extension OfflineManager {
        /// Adds a region directly for testing purposes.
        /// This bypasses the actual download process.
        func addRegionForTesting(_ region: OfflineRegion) {
            applyRegionForTesting(region)
        }

        /// Clears all regions for testing purposes.
        func clearRegionsForTesting() {
            applyClearRegionsForTesting()
        }
    }
#endif
