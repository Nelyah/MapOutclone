import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

// MARK: - Bug: Downloads Not Completing

/// Tests to expose the download completion bug.
/// Bug observed: Downloads show progress (7.2 MB, 6.2 MB) but never transition
/// from .downloading to .complete state, staying stuck with spinner.
///
/// ROOT CAUSE FOUND:
/// The code checks `countOfResourcesCompleted == countOfResourcesExpected` but:
/// - `countOfResourcesExpected` is a LOWER BOUND that may increase during download
/// - `maximumResourcesExpected` starts at UINT64_MAX when unknown
/// - The CORRECT way is to check `pack.state == .complete` (MLNOfflinePackStateComplete = 3)
///
/// From MLNOfflinePack.h:
/// - MLNOfflinePackStateComplete = 3 means "The pack has downloaded to completion."
/// - countOfResourcesExpected is described as "minimum number of resources" (lower bound)
@Suite("Download Completion Bug Tests")
struct DownloadCompletionBugTests {
    // MARK: - Test: Region state transitions correctly when download completes

    @Test("Region transitions to complete state when download finishes")
    func regionTransitionsToCompleteWhenDownloadFinishes() {
        // Setup
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Create a region in downloading state with progress
        var region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 0.99, // Nearly complete
            sizeBytes: 7_200_000, // 7.2 MB like in the screenshot
            state: .downloading
        )

        manager.addRegionForTesting(region)

        // Verify it's in downloading state
        #expect(manager.regions.first?.state == .downloading)
        #expect(manager.regions.first?.downloadProgress == 0.99)

        // Simulate download completing - update to complete state
        region.state = .complete
        region.downloadProgress = 1.0
        manager.addRegionForTesting(region)

        // Verify transition to complete
        #expect(manager.regions.first?.state == .complete)
        #expect(manager.regions.first?.downloadProgress == 1.0)

        manager.clearRegionsForTesting()
    }

    @Test("Complete region is detected by isRegionDownloaded")
    func completeRegionIsDetectedByIsRegionDownloaded() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Add a complete region
        let region = OfflineRegion(
            name: "Complete Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 1.0,
            sizeBytes: 7_200_000,
            state: .complete
        )
        manager.addRegionForTesting(region)

        // Should be detected
        let coordinate = CLLocationCoordinate2D(latitude: 46.25, longitude: 7.25)
        let isDownloaded = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(isDownloaded == true, "Complete region should be detected as downloaded")

        manager.clearRegionsForTesting()
    }

    @Test("Downloading region is NOT detected by isRegionDownloaded")
    func downloadingRegionIsNotDetectedByIsRegionDownloaded() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Add a downloading region (this is the bug - stuck in downloading)
        let region = OfflineRegion(
            name: "Downloading Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 0.99,
            sizeBytes: 7_200_000,
            state: .downloading // Still downloading!
        )
        manager.addRegionForTesting(region)

        // Should NOT be detected as downloaded
        let coordinate = CLLocationCoordinate2D(latitude: 46.25, longitude: 7.25)
        let isDownloaded = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

        #expect(isDownloaded == false, "Downloading region should NOT be detected as downloaded")

        manager.clearRegionsForTesting()
    }
}

// MARK: - Bug: Zoom Not Unlocking After Download

/// Tests to expose the zoom unlock bug.
/// Bug observed: Even after download shows data (7.2 MB), zoom is still locked at level 10.
///
/// Root cause hypothesis: Since downloads never transition to .complete,
/// the isRegionDownloaded check always returns false, keeping zoom locked.
@Suite("Zoom Unlock Bug Tests - Integration")
struct ZoomUnlockIntegrationTests {
    @Test("Zoom should unlock when region download completes")
    func zoomShouldUnlockWhenRegionDownloadCompletes() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let styleManager = MapStyleManager()
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Simulate a complete download
        let region = OfflineRegion(
            name: "Downloaded Region",
            style: .standard, // Match the style manager's default
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 1.0,
            sizeBytes: 7_200_000,
            state: .complete
        )
        manager.addRegionForTesting(region)

        // Check that the region unlocks zoom for coordinates inside
        let centerCoordinate = CLLocationCoordinate2D(latitude: 46.25, longitude: 7.25)
        let isDownloaded = manager.isRegionDownloaded(
            at: centerCoordinate,
            zoom: Int(MapConfig.maxOfflineDownloadZoom), // Zoom 17
            style: styleManager.currentStyle
        )

        #expect(isDownloaded == true, "Zoom should be unlocked for downloaded region")

        // With overzoom enabled, both levels are now equal at 17
        // The distinction is now based on grayscale overlay, not zoom blocking
        #expect(MapConfig.maxOfflineDownloadZoom == MapConfig.maxMapZoom)
        #expect(MapConfig.grayscaleThreshold < MapConfig.maxOfflineDownloadZoom)

        manager.clearRegionsForTesting()
    }

    @Test("Zoom should remain locked when region is still downloading")
    func zoomShouldRemainLockedWhenRegionIsDownloading() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let styleManager = MapStyleManager()

        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        // Simulate a download in progress (THIS IS THE BUG STATE)
        let region = OfflineRegion(
            name: "Downloading Region",
            style: .terrain,
            bounds: bounds,
            minZoom: 10,
            maxZoom: 17,
            downloadProgress: 0.99, // Almost done but not complete
            sizeBytes: 7_200_000,
            state: .downloading // Stuck here!
        )
        manager.addRegionForTesting(region)

        // Check that zoom is NOT unlocked
        let centerCoordinate = CLLocationCoordinate2D(latitude: 46.25, longitude: 7.25)
        let isDownloaded = manager.isRegionDownloaded(
            at: centerCoordinate,
            zoom: Int(MapConfig.maxOfflineDownloadZoom),
            style: styleManager.currentStyle
        )

        #expect(isDownloaded == false, "Zoom should remain locked while downloading")

        manager.clearRegionsForTesting()
    }
}

// MARK: - Download State Requirements

@Suite("Download State Requirements")
struct DownloadStateRequirements {
    @Test("Only .complete state should enable offline features")
    func onlyCompleteStateEnablesOfflineFeatures() {
        UserDefaults.standard.removeObject(forKey: "offline_regions")
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )
        let coordinate = CLLocationCoordinate2D(latitude: 46.25, longitude: 7.25)

        // Test all states
        let states: [DownloadState] = [.pending, .downloading, .complete, .failed]

        for state in states {
            let region = OfflineRegion(
                name: "Test Region",
                style: .terrain,
                bounds: bounds,
                state: state
            )
            manager.addRegionForTesting(region)

            let isDownloaded = manager.isRegionDownloaded(at: coordinate, zoom: 15, style: .terrain)

            if state == .complete {
                #expect(isDownloaded == true, "State .complete should enable offline features")
            } else {
                #expect(isDownloaded == false, "State \(state) should NOT enable offline features")
            }

            manager.clearRegionsForTesting()
        }
    }
}
