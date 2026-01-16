import Foundation

extension OfflineManager {
    /// Updates a region entry in memory if it already exists.
    func updateRegion(_ region: OfflineRegion) {
        if let index = regions.firstIndex(where: { $0.id == region.id }) {
            regions[index] = region
        }
    }

    /// Persists regions using the configured repository.
    func saveRegionsToStorage() {
        do {
            try regionRepository.saveRegions(regions)
        } catch {
            Self.logDebug("Failed to save regions: \(error.localizedDescription)")
        }
    }

    /// Loads regions from the configured repository.
    func loadRegionsFromStorage() {
        do {
            regions = try regionRepository.loadRegions()
        } catch {
            Self.logDebug("Failed to load regions: \(error.localizedDescription)")
            regions = []
        }
    }
}
