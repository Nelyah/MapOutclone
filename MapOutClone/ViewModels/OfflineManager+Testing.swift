import Foundation

extension OfflineManager {
    /// Adds a region directly for testing purposes.
    /// This bypasses the actual download process.
    func addRegionForTesting(_ region: OfflineRegion) {
        if !regions.contains(where: { $0.id == region.id }) {
            regions.append(region)
        } else {
            updateRegion(region)
        }
    }

    /// Clears all regions for testing purposes.
    func clearRegionsForTesting() {
        regions.removeAll()
        try? regionRepository.clearAll()
    }
}
