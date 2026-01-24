import CoreLocation
import Foundation
@testable import MapOutClone

/// A configurable mock for screenshot scenarios.
/// Allows setting specific regions and states for screenshots.
///
/// NOTE: With SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor, this class is @MainActor by default.
/// The mock is kept simple without complex concurrency considerations.
final class ScreenshotOfflineManager: OfflineManaging {
    var regions: [OfflineRegion] = []
    var activeDownloadCount: Int = 0
    var combinedProgress: Double = 0
    var totalDownloadedBytes: Int64 = 0
    var totalDownloadedSize: Int64 = 0
    var isDownloadModeEnabled: Bool = false

    /// Creates a mock offline manager with the specified regions.
    /// - Parameter regions: The regions to display in screenshots.
    init(regions: [OfflineRegion] = []) {
        self.regions = regions
        // Count downloading regions
        activeDownloadCount = regions.filter { $0.state == .downloading }.count
        // Calculate combined progress from downloading regions
        let downloadingRegions = regions.filter { $0.state == .downloading }
        if downloadingRegions.isEmpty {
            combinedProgress = 0
        } else {
            combinedProgress = downloadingRegions.reduce(0) { $0 + $1.downloadProgress }
                / Double(downloadingRegions.count)
        }
        totalDownloadedBytes = regions.filter { $0.state == .downloading }
            .reduce(0) { $0 + Int64(Double($1.sizeBytes) * $1.downloadProgress) }
        totalDownloadedSize = regions.filter { $0.state == .complete }
            .reduce(0) { $0 + $1.sizeBytes }
    }

    func estimateSize(bounds _: CoordinateBounds, style _: MapStyle, maxZoom _: Int) -> Int64 {
        5_000_000
    }

    func downloadRegion(_: OfflineRegion) async throws {}
    func deleteRegion(_: OfflineRegion) async throws {}
    func deleteAllRegions() async throws {}
    func pauseDownload(_: OfflineRegion) {}
    func resumeDownload(_: OfflineRegion) {}

    func isRegionDownloaded(
        at coordinate: CLLocationCoordinate2D,
        zoom: Int,
        style: MapStyle
    ) -> Bool {
        regions.contains { region in
            region.style == style &&
                region.state == .complete &&
                region.bounds.contains(coordinate) &&
                zoom >= region.minZoom && zoom <= region.maxZoom
        }
    }

    func regionsContaining(
        coordinate: CLLocationCoordinate2D,
        style: MapStyle
    ) -> [OfflineRegion] {
        regions.filter {
            $0.bounds.contains(coordinate) && $0.style == style
        }
    }

    // MARK: - Retry Mechanism

    @discardableResult
    func retryTrailDownload(for _: OfflineRegion) async -> Bool {
        false
    }

    func retryAllMissingTrailDownloads() async -> Int {
        0
    }

    func retryFailedDownload(_: OfflineRegion) async throws {}
}
