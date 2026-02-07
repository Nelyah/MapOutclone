import CoreLocation
import Foundation
import MapLibre
import Testing

@testable import MapOutClone

/// Integration test that actually downloads regions and verifies ALL complete.
/// This reproduces the bug where downloads get stuck in "downloading" state.
@Suite("Offline Download Completion Tests")
struct OfflineDownloadCompletionTests {
    /// Downloads one canonical zoom-10 terrain cell and verifies completion.
    ///
    /// This reproduces the production flow where selection is normalized to z10.
    @Test("Canonical z10 terrain download completes")
    func canonicalZoomTenTerrainDownloadCompletes() async throws {
        let manager = makeIsolatedOfflineManager()
        manager.isDownloadModeEnabled = true

        let canonicalCell = GridCell(tileX: 133, tileY: 90, zoom: 10)
        let region = OfflineRegion(
            name: "Canonical z10 Terrain",
            style: .terrain,
            bounds: canonicalCell.bounds,
            minZoom: 10,
            maxZoom: 17,
            state: .pending
        )

        try await manager.downloadRegion(region)

        let timeout: TimeInterval = 180
        let startTime = Date()

        while Date().timeIntervalSince(startTime) < timeout {
            if let current = manager.regions.first(where: { $0.id == region.id }) {
                if current.state == .complete {
                    #expect(current.downloadProgress == 1.0)
                    try? await manager.deleteRegion(current)
                    return
                }
            }

            try await Task.sleep(nanoseconds: 500_000_000)
        }

        let finalRegion = manager.regions.first(where: { $0.id == region.id })
        #expect(
            finalRegion?.state == .complete,
            """
            Canonical z10 terrain region did not complete in \(timeout)s.
            Final state: \(String(describing: finalRegion?.state))
            Final progress: \(String(describing: finalRegion?.downloadProgress))
            """
        )

        if let finalRegion {
            try? await manager.deleteRegion(finalRegion)
        }
    }

    /// Downloads a region with multiple tiles and verifies it transitions to complete.
    @Test("Download completes and region state updates to complete")
    func downloadCompletesSuccessfully() async throws {
        // Clear any existing state

        let manager = makeIsolatedOfflineManager()

        // Enable download mode
        manager.isDownloadModeEnabled = true

        // Create a region that will require ~10+ tiles (larger area, higher zoom)
        // At zoom 14, each tile is ~1km, so 0.1 degree ~= 11km = ~11 tiles per axis
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 47.35, longitude: 8.50),
            northeast: CoordinateBounds.Coordinate(latitude: 47.40, longitude: 8.55)
        )

        let region = OfflineRegion(
            name: "Test Download",
            style: .standard,
            bounds: bounds,
            minZoom: 12,
            maxZoom: 14, // Higher zoom = more tiles
            state: .pending
        )

        // Start download
        try await manager.downloadRegion(region)

        // Wait for download to complete (poll with timeout)
        let timeout: TimeInterval = 60 // 60 seconds max
        let startTime = Date()

        while Date().timeIntervalSince(startTime) < timeout {
            // Check if region is complete
            if let downloadedRegion = manager.regions.first(where: { $0.id == region.id }) {
                if downloadedRegion.state == .complete {
                    // SUCCESS - download completed
                    #expect(downloadedRegion.downloadProgress == 1.0)
                    #expect(downloadedRegion.state == .complete)

                    // Cleanup
                    try? await manager.deleteRegion(downloadedRegion)
                    return
                }

                // Log current state for debugging
                print("Region state: \(downloadedRegion.state), progress: \(downloadedRegion.downloadProgress)")
            }

            // Wait a bit before checking again
            try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        }

        // If we get here, download didn't complete in time - THIS IS THE BUG
        let finalRegion = manager.regions.first(where: { $0.id == region.id })
        #expect(
            finalRegion?.state == .complete,
            """
            BUG REPRODUCED: Download did not complete within \(timeout) seconds.
            Final state: \(String(describing: finalRegion?.state))
            Final progress: \(String(describing: finalRegion?.downloadProgress))
            This confirms the notification/completion bug.
            """
        )

        // Cleanup
        if let finalRegion {
            try? await manager.deleteRegion(finalRegion)
        }
    }

    /// Downloads multiple regions and verifies ALL complete.
    @Test("Multiple downloads all complete successfully")
    func multipleDownloadsAllComplete() async throws {
        let manager = makeIsolatedOfflineManager()
        manager.isDownloadModeEnabled = true

        // Create 3 small regions
        let regions = [
            OfflineRegion(
                name: "Region 1",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 47.37, longitude: 8.54),
                    northeast: CoordinateBounds.Coordinate(latitude: 47.38, longitude: 8.55)
                ),
                minZoom: 10,
                maxZoom: 12,
                state: .pending
            ),
            OfflineRegion(
                name: "Region 2",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 47.38, longitude: 8.54),
                    northeast: CoordinateBounds.Coordinate(latitude: 47.39, longitude: 8.55)
                ),
                minZoom: 10,
                maxZoom: 12,
                state: .pending
            ),
            OfflineRegion(
                name: "Region 3",
                style: .standard,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 47.39, longitude: 8.54),
                    northeast: CoordinateBounds.Coordinate(latitude: 47.40, longitude: 8.55)
                ),
                minZoom: 10,
                maxZoom: 12,
                state: .pending
            ),
        ]

        // Start all downloads
        for region in regions {
            // Download mode can auto-disable when no active downloads remain.
            // Re-enable before each enqueue to keep this test focused on completion behavior.
            manager.isDownloadModeEnabled = true
            try await manager.downloadRegion(region)
        }

        // Wait for all to complete
        let timeout: TimeInterval = 120
        let startTime = Date()

        while Date().timeIntervalSince(startTime) < timeout {
            let currentRegions = manager.regions
            let completeCount = currentRegions.filter { $0.state == .complete }.count
            let downloadingCount = currentRegions.filter { $0.state == .downloading }.count

            print("Progress: \(completeCount)/\(regions.count) complete, \(downloadingCount) downloading")

            if completeCount == regions.count {
                // All complete!
                for region in currentRegions {
                    #expect(region.state == .complete, "Region \(region.name) should be complete")
                    #expect(region.downloadProgress == 1.0, "Region \(region.name) should have 100% progress")
                }

                // Cleanup
                try? await manager.deleteAllRegions()
                return
            }

            try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        }

        // BUG: Not all regions completed
        let finalRegions = manager.regions
        let stuckRegions = finalRegions.filter { $0.state == .downloading }

        #expect(
            stuckRegions.isEmpty,
            """
            BUG REPRODUCED: \(stuckRegions.count) regions stuck in downloading state:
            \(stuckRegions.map { "- \($0.name): \($0.state), progress: \($0.downloadProgress)" }.joined(separator: "\n"))
            """
        )

        // Cleanup
        try? await manager.deleteAllRegions()
    }

    /// Verifies that pack progress notifications are actually received.
    @Test("Pack progress notifications are received")
    func packProgressNotificationsReceived() async throws {
        let manager = makeIsolatedOfflineManager()
        manager.isDownloadModeEnabled = true

        // Track if we receive any progress notifications
        var receivedProgressUpdate = false
        var lastProgress: Double = 0

        // Create small region
        let region = OfflineRegion(
            name: "Notification Test",
            style: .standard,
            bounds: CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 47.37, longitude: 8.54),
                northeast: CoordinateBounds.Coordinate(latitude: 47.38, longitude: 8.55)
            ),
            minZoom: 10,
            maxZoom: 13,
            state: .pending
        )

        try await manager.downloadRegion(region)

        // Poll for progress updates
        let timeout: TimeInterval = 60
        let startTime = Date()

        while Date().timeIntervalSince(startTime) < timeout {
            if let currentRegion = manager.regions.first(where: { $0.id == region.id }) {
                if currentRegion.downloadProgress > lastProgress {
                    receivedProgressUpdate = true
                    lastProgress = currentRegion.downloadProgress
                    print("Progress update received: \(currentRegion.downloadProgress)")
                }

                if currentRegion.state == .complete {
                    break
                }
            }

            try await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds
        }

        #expect(
            receivedProgressUpdate,
            """
            BUG: No progress updates received!
            This means MLNOfflinePackProgressChanged notifications are not firing.
            Last progress: \(lastProgress)
            """
        )

        // Cleanup
        if let finalRegion = manager.regions.first(where: { $0.id == region.id }) {
            try? await manager.deleteRegion(finalRegion)
        }
    }
}
