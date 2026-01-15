import CoreLocation
import Foundation

/// Protocol for managing offline map regions.
/// Enables dependency injection and testability.
protocol OfflineManaging: AnyObject {
    /// All offline regions, including pending and downloaded.
    var regions: [OfflineRegion] { get }

    /// Currently active downloads.
    var activeDownloadCount: Int { get }

    /// Combined progress across all active downloads (0.0 to 1.0).
    var combinedProgress: Double { get }

    /// Total bytes downloaded across all active downloads.
    var totalDownloadedBytes: Int64 { get }

    /// Total size of all completed downloaded regions.
    var totalDownloadedSize: Int64 { get }

    /// Whether download mode is enabled. Downloads are only allowed when this is true.
    var isDownloadModeEnabled: Bool { get set }

    /// Estimates the download size for a region.
    func estimateSize(bounds: CoordinateBounds, style: MapStyle, maxZoom: Int) -> Int64

    /// Deletes all downloaded regions.
    func deleteAllRegions() async throws

    /// Starts downloading a region.
    func downloadRegion(_ region: OfflineRegion) async throws

    /// Deletes a downloaded region.
    func deleteRegion(_ region: OfflineRegion) async throws

    /// Pauses an active download.
    func pauseDownload(_ region: OfflineRegion)

    /// Resumes a paused download.
    func resumeDownload(_ region: OfflineRegion)

    /// Checks if a coordinate at a given zoom level has offline data available.
    func isRegionDownloaded(at coordinate: CLLocationCoordinate2D, zoom: Int, style: MapStyle) -> Bool

    /// Returns all downloaded regions that contain the given coordinate.
    func regionsContaining(coordinate: CLLocationCoordinate2D, style: MapStyle) -> [OfflineRegion]
}
