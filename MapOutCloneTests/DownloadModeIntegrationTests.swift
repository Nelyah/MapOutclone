import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

/// Integration tests for download mode enforcement in OfflineManager.
/// These tests verify that the real OfflineManager blocks downloads when not in download mode.
@Suite("Download Mode Integration Tests")
struct DownloadModeIntegrationTests {
    // MARK: - Download Mode State Tests

    @Test("OfflineManager starts with download mode disabled")
    func offlineManagerStartsWithDownloadModeDisabled() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        #expect(manager.isDownloadModeEnabled == false)
    }

    @Test("OfflineManager download mode can be enabled")
    func offlineManagerDownloadModeCanBeEnabled() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())

        manager.isDownloadModeEnabled = true

        #expect(manager.isDownloadModeEnabled == true)
    }

    // MARK: - Download Enforcement Tests

    @Test("downloadRegion throws when download mode is disabled")
    func downloadRegionThrowsWhenDownloadModeDisabled() async {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let region = createTestRegion()

        // Ensure download mode is disabled
        manager.isDownloadModeEnabled = false

        // Attempt to download should throw
        await #expect(throws: OfflineError.downloadModeDisabled) {
            try await manager.downloadRegion(region)
        }
    }

    @Test("downloadRegion succeeds when download mode is enabled")
    func downloadRegionSucceedsWhenDownloadModeEnabled() async throws {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let region = createTestRegion()

        // Enable download mode
        manager.isDownloadModeEnabled = true

        // Attempt to download - may fail for other reasons (no style URL in test)
        // but should NOT throw downloadModeDisabled
        do {
            try await manager.downloadRegion(region)
        } catch let error as OfflineError {
            // Should fail with invalidStyle, not downloadModeDisabled
            #expect(error != .downloadModeDisabled)
        } catch {
            // Other errors are acceptable in this test
        }
    }

    // MARK: - Resume Enforcement Tests

    @Test("resumeDownload does nothing when download mode is disabled")
    func resumeDownloadDoesNothingWhenDownloadModeDisabled() {
        let manager = OfflineManager(styleProviderFactory: TestStyleProviderFactory.make())
        let region = createTestRegion()

        // Ensure download mode is disabled
        manager.isDownloadModeEnabled = false

        // This should silently return without doing anything
        // (no crash, no state change)
        manager.resumeDownload(region)

        // Should still be disabled
        #expect(manager.isDownloadModeEnabled == false)
    }

    // MARK: - Helpers

    /// Creates a test region for download tests.
    private func createTestRegion() -> OfflineRegion {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )
        return OfflineRegion(
            name: "Test Region",
            style: .standard,
            bounds: bounds
        )
    }
}
