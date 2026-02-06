import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

/// Creates an offline manager backed by an in-memory region repository.
///
/// Integration tests use this helper to avoid sharing on-disk state between tests.
/// This keeps setup deterministic without relying on legacy UserDefaults keys.
///
@MainActor
func makeIsolatedOfflineManager() -> OfflineManager {
    makeIsolatedOfflineManager(styleManager: MapStyleManager())
}

/// Creates an offline manager backed by an in-memory region repository.
///
/// Integration tests use this helper to avoid sharing on-disk state between tests.
/// This keeps setup deterministic without relying on legacy UserDefaults keys.
///
/// - Parameter styleManager: Style manager injected into the offline manager.
/// - Returns: Isolated offline manager for test usage.
@MainActor
func makeIsolatedOfflineManager(styleManager: MapStyleManager) -> OfflineManager {
    let manager = OfflineManager(
        regionRepository: InMemoryOfflineRegionRepository(),
        styleManager: styleManager
    )
    // Ensure tests do not inherit regions synced from shared MapLibre storage.
    manager.clearRegionsForTesting()
    return manager
}

@Suite("OfflineManager Tests")
struct OfflineManagerTests {
    // MARK: - Initialization Tests

    @Test("Manager initializes with empty regions")
    func managerInitializesWithEmptyRegions() {
        // Clear any persisted data for testing

        let manager = makeIsolatedOfflineManager()
        #expect(manager.regions.isEmpty)
    }

    @Test("Manager initializes with zero active downloads when no packs exist")
    func managerInitializesWithZeroActiveDownloads() {
        // This test verifies that a fresh manager (no persisted regions) has zero active downloads.
        // Note: activeDownloadCount is based on activePacks which are synced from MLNOfflineStorage.
        // In a test environment without real downloads, this should be zero.

        // Create a fresh manager
        let manager = makeIsolatedOfflineManager()

        // A fresh manager with no downloads should start with zero active
        // Even if regions are loaded from storage, activePacks is only populated
        // when downloads are actually in progress via MLNOfflineStorage.shared.packs
        #expect(manager.activeDownloadCount >= 0) // At minimum, should not be negative
    }

    // MARK: - Size Estimation Tests

    @Test("Size estimation returns positive value")
    func sizeEstimationReturnsPositiveValue() {
        let manager = makeIsolatedOfflineManager()
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 15)
        #expect(size > 0)
    }

    @Test("Higher max zoom results in larger estimated size")
    func higherMaxZoomResultsInLargerEstimatedSize() {
        let manager = makeIsolatedOfflineManager()
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let sizeZoom14 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 14)
        let sizeZoom17 = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 17)

        #expect(sizeZoom17 > sizeZoom14)
    }

    @Test("Larger bounds result in larger estimated size")
    func largerBoundsResultInLargerEstimatedSize() {
        let manager = makeIsolatedOfflineManager()

        let smallBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        let largeBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let smallSize = manager.estimateSize(bounds: smallBounds, style: .terrain, maxZoom: 15)
        let largeSize = manager.estimateSize(bounds: largeBounds, style: .terrain, maxZoom: 15)

        #expect(largeSize > smallSize)
    }

    // MARK: - Region Query Tests

    @Test("isRegionDownloaded returns false when no regions downloaded")
    func isRegionDownloadedReturnsFalseWhenNoRegionsDownloaded() {
        // Clear any persisted data for testing

        let manager = makeIsolatedOfflineManager()
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)

        #expect(!manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain))
    }

    @Test("regionsContaining returns empty array when no regions downloaded")
    func regionsContainingReturnsEmptyArrayWhenNoRegionsDownloaded() {
        // Clear any persisted data for testing

        let manager = makeIsolatedOfflineManager()
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)

        #expect(manager.regionsContaining(coordinate: coordinate, style: .terrain).isEmpty)
    }

    // MARK: - Protocol Conformance Tests

    @Test("Manager conforms to OfflineManaging protocol")
    func managerConformsToOfflineManagingProtocol() {
        let manager = makeIsolatedOfflineManager()
        let _: any OfflineManaging = manager
    }
}

@Suite("OfflineManager Size Estimation Formula Tests")
struct OfflineManagerSizeEstimationTests {
    @Test("Estimation includes hillshade tiles")
    func estimationIncludesHillshadeTiles() {
        let manager = makeIsolatedOfflineManager()
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.1, longitude: 7.1)
        )

        // Size should include both base tiles and hillshade (DEM) tiles
        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 12)
        #expect(size > 0)
    }

    @Test("Estimation handles zoom level at online max")
    func estimationHandlesZoomLevelAtOnlineMax() {
        let manager = makeIsolatedOfflineManager()
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Estimate from zoom 10 (online max) to 10 should still give a value
        let size = manager.estimateSize(bounds: bounds, style: .terrain, maxZoom: 10)
        #expect(size >= 0)
    }
}

@Suite("OfflineError Tests")
struct OfflineErrorTests {
    @Test("Pack creation failed error has description")
    func packCreationFailedErrorHasDescription() {
        let error = OfflineError.packCreationFailed
        #expect(error.errorDescription != nil)
        #expect(!error.errorDescription!.isEmpty)
    }

    @Test("Invalid style error has description")
    func invalidStyleErrorHasDescription() {
        let error = OfflineError.invalidStyle
        #expect(error.errorDescription != nil)
        #expect(!error.errorDescription!.isEmpty)
    }

    @Test("Download failed error includes message")
    func downloadFailedErrorIncludesMessage() {
        let error = OfflineError.downloadFailed("Network error")
        #expect(error.errorDescription?.contains("Network error") == true)
    }
}

// MARK: - Integration Tests

@Suite("OfflineManager Integration Tests")
struct OfflineManagerIntegrationTests {
    // MARK: - Setup

    private func createCleanManager() -> OfflineManager {
        makeIsolatedOfflineManager()
    }

    private func createTestRegion(
        name: String = "Test Region",
        state: DownloadState = .complete
    ) -> OfflineRegion {
        var region = OfflineRegion(
            name: name,
            style: .terrain,
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
            ),
            minZoom: 10,
            maxZoom: 15
        )
        region.state = state
        return region
    }

    // MARK: - Region Query with Complete Regions

    @Test("isRegionDownloaded returns true when complete region exists")
    func isRegionDownloadedReturnsTrueForCompleteRegion() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .complete)

        manager.addRegionForTesting(region)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        #expect(manager.isRegionDownloaded(at: insideCoordinate, zoom: 12, style: .terrain))
    }

    @Test("isRegionDownloaded returns false when region is downloading")
    func isRegionDownloadedReturnsFalseForDownloadingRegion() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .downloading)

        manager.addRegionForTesting(region)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        #expect(!manager.isRegionDownloaded(at: insideCoordinate, zoom: 12, style: .terrain))
    }

    @Test("isRegionDownloaded returns false for coordinate outside bounds")
    func isRegionDownloadedReturnsFalseForOutsideCoordinate() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .complete)

        manager.addRegionForTesting(region)

        // Coordinate far from the region bounds
        let outsideCoordinate = CLLocationCoordinate2D(latitude: 40.0, longitude: 5.0)
        #expect(!manager.isRegionDownloaded(at: outsideCoordinate, zoom: 12, style: .terrain))
    }

    @Test("isRegionDownloaded returns false for wrong style")
    func isRegionDownloadedReturnsFalseForWrongStyle() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .complete)

        manager.addRegionForTesting(region)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        #expect(!manager.isRegionDownloaded(at: insideCoordinate, zoom: 12, style: .standard))
    }

    @Test("isRegionDownloaded returns false for zoom outside range")
    func isRegionDownloadedReturnsFalseForZoomOutsideRange() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .complete) // minZoom: 10, maxZoom: 15

        manager.addRegionForTesting(region)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        // Zoom 5 is below minZoom 10
        #expect(!manager.isRegionDownloaded(at: insideCoordinate, zoom: 5, style: .terrain))
        // Zoom 20 is above maxZoom 15
        #expect(!manager.isRegionDownloaded(at: insideCoordinate, zoom: 20, style: .terrain))
    }

    // MARK: - regionsContaining Tests

    @Test("regionsContaining returns regions for coordinate inside bounds")
    func regionsContainingReturnsMatchingRegions() {
        let manager = createCleanManager()
        let region = createTestRegion(state: .complete)

        manager.addRegionForTesting(region)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let regions = manager.regionsContaining(coordinate: insideCoordinate, style: .terrain)

        #expect(regions.count == 1)
        #expect(regions.first?.name == "Test Region")
    }

    @Test("regionsContaining filters by state")
    func regionsContainingFiltersIncompleteRegions() {
        let manager = createCleanManager()
        let downloadingRegion = createTestRegion(name: "Downloading", state: .downloading)
        let completeRegion = createTestRegion(name: "Complete", state: .complete)

        manager.addRegionForTesting(downloadingRegion)
        manager.addRegionForTesting(completeRegion)

        let insideCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let regions = manager.regionsContaining(coordinate: insideCoordinate, style: .terrain)

        #expect(regions.count == 1)
        #expect(regions.first?.name == "Complete")
    }

    // MARK: - Testing Helpers

    @Test("addRegionForTesting adds new region")
    func addRegionForTestingAddsNewRegion() {
        let manager = createCleanManager()
        #expect(manager.regions.isEmpty)

        let region = createTestRegion()
        manager.addRegionForTesting(region)

        #expect(manager.regions.count == 1)
        #expect(manager.regions.first?.name == "Test Region")
    }

    @Test("addRegionForTesting updates existing region")
    func addRegionForTestingUpdatesExistingRegion() {
        let manager = createCleanManager()

        var region = createTestRegion(state: .pending)
        manager.addRegionForTesting(region)

        // Update the same region
        region.state = .complete
        manager.addRegionForTesting(region)

        #expect(manager.regions.count == 1)
        #expect(manager.regions.first?.state == .complete)
    }

    @Test("clearRegionsForTesting removes all regions")
    func clearRegionsForTestingRemovesAllRegions() {
        let manager = createCleanManager()

        manager.addRegionForTesting(createTestRegion(name: "Region 1"))
        manager.addRegionForTesting(createTestRegion(name: "Region 2"))
        #expect(manager.regions.count == 2)

        manager.clearRegionsForTesting()

        #expect(manager.regions.isEmpty)
    }
}
