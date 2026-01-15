import CoreLocation
import Foundation

/// Mock implementation of OfflineManaging for unit tests.
/// This mock allows testing code that depends on OfflineManaging without requiring MapLibre.
final class MockOfflineManager: OfflineManaging {
    var regions: [OfflineRegion] = []
    var fixedSizeEstimate: Int64 = 5_000_000
    var activeDownloadCount: Int = 0
    var combinedProgress: Double = 0
    var totalDownloadedBytes: Int64 = 0
    var totalDownloadedSize: Int64 = 0
    var isDownloadModeEnabled: Bool = false

    /// Estimates the download size for the given bounds and style.
    /// Returns the fixed estimate value set on this mock.
    func estimateSize(bounds _: CoordinateBounds, style _: MapStyle, maxZoom _: Int) -> Int64 {
        fixedSizeEstimate
    }

    /// Downloads a region (no-op in mock).
    func downloadRegion(_: OfflineRegion) async throws {}

    /// Deletes a region (no-op in mock).
    func deleteRegion(_: OfflineRegion) async throws {}

    /// Deletes all regions (no-op in mock).
    func deleteAllRegions() async throws {}

    /// Pauses a download (no-op in mock).
    func pauseDownload(_: OfflineRegion) {}

    /// Resumes a download (no-op in mock).
    func resumeDownload(_: OfflineRegion) {}

    /// Checks if a region is downloaded at the given coordinate and zoom.
    /// Always returns false in the mock by default.
    func isRegionDownloaded(
        at _: CLLocationCoordinate2D,
        zoom _: Int,
        style _: MapStyle
    ) -> Bool {
        false
    }

    /// Returns regions containing the given coordinate.
    /// Always returns empty array in the mock by default.
    func regionsContaining(
        coordinate _: CLLocationCoordinate2D,
        style _: MapStyle
    ) -> [OfflineRegion] {
        []
    }
}
