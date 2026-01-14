import CoreLocation
import Testing

@testable import MapOutClone

/// Tests that reproduce and verify the grayscale overlay bug fix.
///
/// Bug: "we only get grey grids even if parts of the current view has been downloaded"
///
/// The expected behavior is:
/// - Non-downloaded areas show gray overlay with grid lines and download icons
/// - Downloaded areas show as transparent cutouts (map visible through holes)
/// - In non-download mode at high zoom, ideally show semi-transparent overlay without grid UI
@Suite("Grayscale Overlay Bug Reproduction Tests")
struct GrayscaleOverlayBugTests {
    // MARK: - Bug Scenario Tests

    @Test("Cutout regions are calculated for completed downloads")
    func cutoutRegionsCalculatedForCompletedDownloads() {
        // Setup: User has downloaded a region in Switzerland
        let switzerlandBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.5),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.5)
        )

        var downloadedRegion = OfflineRegion(
            name: "Switzerland Alps",
            style: .standard,
            bounds: switzerlandBounds,
            minZoom: 10,
            maxZoom: 17
        )
        downloadedRegion.state = .complete

        // User is viewing at zoom 12 (above grayscale threshold of 10)
        let currentZoom: Double = 12

        // Visible area overlaps with downloaded region
        let visibleBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.5, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.5, longitude: 9.0)
        )

        // Calculate cutout regions
        let cutouts = GridOverlayCalculator.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: currentZoom,
            downloadedRegions: [downloadedRegion]
        )

        // ASSERT: The downloaded region should appear as a cutout
        #expect(cutouts.count == 1, "Downloaded region should create a cutout")
        #expect(cutouts.first == switzerlandBounds, "Cutout should match downloaded region bounds")
    }

    @Test("Grid cells inside downloaded regions are marked as downloaded")
    func gridCellsInsideDownloadedRegionsMarkedDownloaded() {
        // Setup: User has downloaded a region
        let downloadedBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 10.0)
        )

        var downloadedRegion = OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: downloadedBounds,
            minZoom: 10,
            maxZoom: 17
        )
        downloadedRegion.state = .complete

        // Create grid cells - one inside, one outside the downloaded region
        let cellInside = GridCell(tileX: 133, tileY: 90, zoom: 8) // Switzerland area
        let cellOutside = GridCell(tileX: 140, tileY: 90, zoom: 8) // Far from Switzerland

        let currentZoom: Double = 12

        let isInsideDownloaded = GridOverlayCalculator.isCellDownloaded(
            cell: cellInside,
            currentZoom: currentZoom,
            downloadedRegions: [downloadedRegion]
        )

        let isOutsideDownloaded = GridOverlayCalculator.isCellDownloaded(
            cell: cellOutside,
            currentZoom: currentZoom,
            downloadedRegions: [downloadedRegion]
        )

        // Verify cell inside is marked downloaded, cell outside is not
        let cellInsideCenter = cellInside.bounds.center
        let cellInsideInBounds = downloadedBounds.contains(cellInsideCenter)

        if cellInsideInBounds {
            #expect(isInsideDownloaded, "Cell inside downloaded region should be marked as downloaded")
        }
        #expect(!isOutsideDownloaded, "Cell outside downloaded region should NOT be marked as downloaded")
    }

    @Test("GrayscaleService correctly filters by download state")
    func grayscaleServiceFiltersIncompleteDownloads() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 10.0)
        )

        // Create regions with different states
        var completeRegion = OfflineRegion(name: "Complete", style: .standard, bounds: bounds, minZoom: 10, maxZoom: 17)
        completeRegion.state = .complete

        var downloadingRegion = OfflineRegion(
            name: "Downloading",
            style: .standard,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17
        )
        downloadingRegion.state = .downloading

        var pendingRegion = OfflineRegion(name: "Pending", style: .standard, bounds: bounds, minZoom: 10, maxZoom: 17)
        pendingRegion.state = .pending

        var failedRegion = OfflineRegion(name: "Failed", style: .standard, bounds: bounds, minZoom: 10, maxZoom: 17)
        failedRegion.state = .failed

        let visibleBounds = bounds
        let currentZoom: Double = 12

        // Only complete regions should create cutouts
        let cutoutsWithAll = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: visibleBounds,
            currentZoom: currentZoom,
            downloadedRegions: [completeRegion, downloadingRegion, pendingRegion, failedRegion]
        )

        #expect(cutoutsWithAll.count == 1, "Only complete downloads should create cutouts")
    }

    @Test("Overlay should show when zoom exceeds threshold regardless of download mode")
    func overlayShowsAtHighZoomRegardlessOfDownloadMode() {
        // Test that grayscale shows at high zoom even when not in download mode
        let shouldShowAtHighZoom = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 12, // Above threshold of 10
            isInDownloadMode: false
        )

        #expect(shouldShowAtHighZoom, "Grayscale should show at high zoom")

        // Also shows in download mode
        let shouldShowInDownloadMode = GrayscaleOverlayService.shouldShowGrayscale(
            currentZoom: 8, // Below threshold
            isInDownloadMode: true
        )

        #expect(shouldShowInDownloadMode, "Grayscale should show in download mode")
    }

    @Test("Completed downloads create cutouts while downloading ones do not")
    func completedVsDownloadingCutouts() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 10.0)
        )

        // Create one completed and one downloading region
        var completedRegion = OfflineRegion(
            name: "Completed",
            style: .standard,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17
        )
        completedRegion.state = .complete

        var downloadingRegion = OfflineRegion(
            name: "Downloading",
            style: .standard,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17
        )
        downloadingRegion.state = .downloading
        downloadingRegion.downloadProgress = 0.65

        let currentZoom: Double = 12

        // Only completed regions should create cutouts
        let cutoutsWithCompleted = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: bounds,
            currentZoom: currentZoom,
            downloadedRegions: [completedRegion]
        )

        let cutoutsWithDownloading = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: bounds,
            currentZoom: currentZoom,
            downloadedRegions: [downloadingRegion]
        )

        #expect(cutoutsWithCompleted.count == 1, "Completed region should create a cutout")
        #expect(cutoutsWithDownloading.count == 0, "Downloading region should NOT create a cutout")
    }

    @Test("Cutouts appear regardless of current zoom level")
    func cutoutsAppearRegardlessOfZoom() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 10.0)
        )

        var region = OfflineRegion(
            name: "Test",
            style: .standard,
            bounds: bounds,
            minZoom: 12,
            maxZoom: 15
        )
        region.state = .complete

        // Cutouts should appear at ANY zoom level for completed downloads
        // because the download represents offline data availability

        // Zoom 11 is below minZoom 12 - should still create cutout
        let cutoutsAtZoom11 = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: bounds,
            currentZoom: 11,
            downloadedRegions: [region]
        )

        #expect(cutoutsAtZoom11.count == 1, "Cutout should appear even below region minZoom")

        // Zoom 16 is above maxZoom 15 - should still create cutout
        let cutoutsAtZoom16 = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: bounds,
            currentZoom: 16,
            downloadedRegions: [region]
        )

        #expect(cutoutsAtZoom16.count == 1, "Cutout should appear even above region maxZoom")

        // Zoom 13 is within range - should create cutout
        let cutoutsAtZoom13 = GrayscaleOverlayService.calculateCutoutRegions(
            visibleBounds: bounds,
            currentZoom: 13,
            downloadedRegions: [region]
        )

        #expect(cutoutsAtZoom13.count == 1, "Cutout should appear within region zoom range")
    }
}
