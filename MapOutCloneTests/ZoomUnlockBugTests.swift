import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

// MARK: - Bug 1: Zoom Unlock Tests

/// Tests for the zoom unlock bug fix.
/// Bug: Downloaded regions weren't unlocking zoom past level 10.
/// Root cause: SwiftUI wasn't tracking changes to offlineManager.regions.
@Suite("Zoom Unlock Bug Tests")
struct ZoomUnlockBugTests {
    @Test("isRegionDownloaded returns true for complete region containing coordinate")
    func isRegionDownloadedReturnsTrueForCompleteRegion() {
        // Clear any persisted data
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Create a complete region
        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .complete
        )
        region.downloadProgress = 1.0

        // Add region using testing helper
        manager.addRegionForTesting(region)

        // Coordinate inside bounds should return true
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let result = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(result == true)

        // Cleanup
        manager.clearRegionsForTesting()
    }

    @Test("isRegionDownloaded returns false for downloading region")
    func isRegionDownloadedReturnsFalseForDownloadingRegion() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Create a region that's still downloading
        let region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 0.5,
            state: .downloading
        )

        manager.addRegionForTesting(region)

        // Should return false - region is not complete
        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let result = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(result == false)

        manager.clearRegionsForTesting()
    }

    @Test("isRegionDownloaded returns false for pending region")
    func isRegionDownloadedReturnsFalseForPendingRegion() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Create a pending region
        let region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .pending
        )

        manager.addRegionForTesting(region)

        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let result = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(result == false)

        manager.clearRegionsForTesting()
    }

    @Test("isRegionDownloaded returns false for coordinate outside bounds")
    func isRegionDownloadedReturnsFalseForCoordinateOutsideBounds() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .complete
        )
        region.downloadProgress = 1.0

        manager.addRegionForTesting(region)

        // Coordinate outside bounds (north of the region)
        let coordinate = CLLocationCoordinate2D(latitude: 48.0, longitude: 7.5)
        let result = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(result == false)

        manager.clearRegionsForTesting()
    }

    @Test("isRegionDownloaded respects style matching")
    func isRegionDownloadedRespectsStyleMatching() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Create a complete region with terrain style
        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .complete
        )
        region.downloadProgress = 1.0

        manager.addRegionForTesting(region)

        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)

        // Should return true for matching style
        let resultTerrain = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)
        #expect(resultTerrain == true)

        // Should return false for different style
        let resultStandard = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .standard)
        #expect(resultStandard == false)

        manager.clearRegionsForTesting()
    }

    @Test("isRegionDownloaded respects zoom range")
    func isRegionDownloadedRespectsZoomRange() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Create a complete region with zoom range 10-15
        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 15,
            state: .complete
        )
        region.downloadProgress = 1.0

        manager.addRegionForTesting(region)

        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)

        // Should return true for zoom within range
        let resultZoom12 = manager.isRegionDownloaded(at: coordinate, zoom: 12, style: .terrain)
        #expect(resultZoom12 == true)

        // Should return false for zoom above max
        let resultZoom17 = manager.isRegionDownloaded(at: coordinate, zoom: 17, style: .terrain)
        #expect(resultZoom17 == false)

        manager.clearRegionsForTesting()
    }

    @Test("regionsContaining returns matching complete regions")
    func regionsContainingReturnsMatchingCompleteRegions() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .complete
        )
        region.downloadProgress = 1.0

        manager.addRegionForTesting(region)

        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let regions = manager.regionsContaining(coordinate: coordinate, style: .terrain)

        #expect(regions.count == 1)
        #expect(regions.first?.name == "Test Region")

        manager.clearRegionsForTesting()
    }

    @Test("regionsContaining excludes incomplete regions")
    func regionsContainingExcludesIncompleteRegions() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Add a downloading region
        let downloadingRegion = OfflineRegion(
            name: "Downloading Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 0.5,
            state: .downloading
        )
        manager.addRegionForTesting(downloadingRegion)

        // Add a complete region
        var completeRegion = OfflineRegion(
            name: "Complete Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .complete
        )
        completeRegion.downloadProgress = 1.0
        manager.addRegionForTesting(completeRegion)

        let coordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let regions = manager.regionsContaining(coordinate: coordinate, style: .terrain)

        // Should only return the complete region
        #expect(regions.count == 1)
        #expect(regions.first?.name == "Complete Region")

        manager.clearRegionsForTesting()
    }
}

// MARK: - Testing Helpers Verification

@Suite("Testing Helpers Tests")
struct TestingHelpersTests {
    @Test("addRegionForTesting adds region to manager")
    func addRegionForTestingAddsRegion() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let region = OfflineRegion(
            name: "Test",
            style: .terrain,
            bounds: bounds
        )

        #expect(manager.regions.isEmpty)

        manager.addRegionForTesting(region)

        #expect(manager.regions.count == 1)

        manager.clearRegionsForTesting()
    }

    @Test("clearRegionsForTesting removes all regions")
    func clearRegionsForTestingRemovesAllRegions() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")

        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let region1 = OfflineRegion(name: "Test1", style: .terrain, bounds: bounds)
        let region2 = OfflineRegion(name: "Test2", style: .standard, bounds: bounds)

        manager.addRegionForTesting(region1)
        manager.addRegionForTesting(region2)

        #expect(manager.regions.count == 2)

        manager.clearRegionsForTesting()

        #expect(manager.regions.isEmpty)
    }
}
