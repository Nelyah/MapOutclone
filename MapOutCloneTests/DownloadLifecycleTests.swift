import Foundation
import Testing

@testable import MapOutClone

/// Tests for centralized download lifecycle management.
///
/// These tests verify that `disableDownloadModeIfComplete()` correctly auto-disables
/// download mode when all downloads finish, and that the network blocker registration
/// follows the correct lifecycle (register on start, unregister on complete).
@Suite("Download Lifecycle Tests")
struct DownloadLifecycleTests {
    // MARK: - Helpers

    /// Creates a test OfflineManager with injected mock network policy.
    @MainActor
    private func makeManager(
        regions: [OfflineRegion] = [],
        networkPolicy: LifecycleTrackingPolicy? = nil
    ) -> (OfflineManager, LifecycleTrackingPolicy) {
        let policy = networkPolicy ?? LifecycleTrackingPolicy()
        let manager = OfflineManager.createForTesting(
            regions: regions,
            regionRepository: InMemoryOfflineRegionRepository(),
            networkPolicy: policy
        )
        return (manager, policy)
    }

    /// Creates a test OfflineRegion with the given state.
    private func makeRegion(
        name: String = "TestRegion",
        state: DownloadState = .pending
    ) -> OfflineRegion {
        OfflineRegion(
            name: name,
            style: .terrain,
            bounds: CoordinateBounds(
                southwest: .init(latitude: 46.0, longitude: 6.0),
                northeast: .init(latitude: 47.0, longitude: 7.0)
            ),
            minZoom: 8,
            maxZoom: 14,
            state: state
        )
    }

    // MARK: - disableDownloadModeIfComplete

    @Test("Download mode disables when no active downloads remain")
    @MainActor
    func downloadModeDisablesWhenNoActiveDownloads() {
        let region = makeRegion(state: .complete)
        let (manager, _) = makeManager(regions: [region])

        // Manually enable download mode
        manager.isDownloadModeEnabled = true
        #expect(manager.isDownloadModeEnabled == true)

        // activeDownloadCount should be 0 (region is complete)
        #expect(manager.activeDownloadCount == 0)

        // This should disable download mode
        manager.disableDownloadModeIfComplete()
        #expect(manager.isDownloadModeEnabled == false)
    }

    @Test("Download mode stays enabled when downloads are still active")
    @MainActor
    func downloadModeStaysEnabledWhenDownloadsActive() {
        let region = makeRegion(state: .downloading)
        let (manager, _) = makeManager(regions: [region])
        manager.isDownloadModeEnabled = true

        // activeDownloadCount should be 1
        #expect(manager.activeDownloadCount == 1)

        // Should NOT disable
        manager.disableDownloadModeIfComplete()
        #expect(manager.isDownloadModeEnabled == true)
    }

    @Test("disableDownloadModeIfComplete is no-op when already disabled")
    @MainActor
    func disableDownloadModeIfCompleteNoOpWhenAlreadyDisabled() {
        let (manager, _) = makeManager()
        #expect(manager.isDownloadModeEnabled == false)

        // Should be a no-op, not crash
        manager.disableDownloadModeIfComplete()
        #expect(manager.isDownloadModeEnabled == false)
    }

    // MARK: - Network Policy Lifecycle

    @Test("registerActiveDownload calls addActiveDownload on policy")
    @MainActor
    func registerActiveDownloadCallsPolicy() {
        let region = makeRegion(state: .downloading)
        let (manager, policy) = makeManager(regions: [region])

        manager.registerActiveDownload(for: region)

        #expect(policy.addActiveDownloadCallCount == 1)
        #expect(policy.lastAddedRegionID == region.id)
        #expect(policy.activeDownloads.contains(region.id))
    }

    @Test("unregisterActiveDownload calls removeActiveDownload on policy")
    @MainActor
    func unregisterActiveDownloadCallsPolicy() {
        let region = makeRegion(state: .downloading)
        let (manager, policy) = makeManager(regions: [region])

        // Register first, then unregister
        manager.registerActiveDownload(for: region)
        manager.unregisterActiveDownload(regionID: region.id)

        #expect(policy.removeActiveDownloadCallCount == 1)
        #expect(policy.lastRemovedRegionID == region.id)
        #expect(!policy.activeDownloads.contains(region.id))
    }

    @Test("registerCompletedRegion does not enable network access after active tracking is removed")
    @MainActor
    func registerCompletedRegionDoesNotEnableNetworkAccessAfterActiveTrackingIsRemoved() {
        var region = makeRegion(state: .downloading)
        let (manager, policy) = makeManager(regions: [region])

        manager.registerActiveDownload(for: region)
        manager.unregisterActiveDownload(regionID: region.id)
        manager.registerCompletedRegion(for: region)

        region.state = .complete
        #expect(!policy.activeDownloads.contains(region.id))
        #expect(!policy.completedDownloads.contains(region.id))
    }

    // MARK: - Mixed Region States

    @Test("activeDownloadCount only counts downloading regions")
    @MainActor
    func activeDownloadCountOnlyCountsDownloading() {
        let regions = [
            makeRegion(name: "Complete", state: .complete),
            makeRegion(name: "Downloading", state: .downloading),
            makeRegion(name: "Pending", state: .pending),
            makeRegion(name: "Failed", state: .failed),
        ]
        let (manager, _) = makeManager(regions: regions)

        #expect(manager.activeDownloadCount == 1)
    }

    @Test("disableDownloadModeIfComplete with mixed states stays enabled")
    @MainActor
    func disableWithMixedStatesStaysEnabled() {
        let regions = [
            makeRegion(name: "Complete", state: .complete),
            makeRegion(name: "StillDownloading", state: .downloading),
        ]
        let (manager, _) = makeManager(regions: regions)
        manager.isDownloadModeEnabled = true

        manager.disableDownloadModeIfComplete()

        // Should NOT disable because one region is still downloading
        #expect(manager.isDownloadModeEnabled == true)
    }

    @Test("Download mode disables when last download fails")
    @MainActor
    func downloadModeDisablesWhenLastDownloadFails() {
        // All regions are in terminal states (complete or failed)
        let regions = [
            makeRegion(name: "Complete", state: .complete),
            makeRegion(name: "Failed", state: .failed),
        ]
        let (manager, _) = makeManager(regions: regions)
        manager.isDownloadModeEnabled = true

        // No downloads are "downloading", so count is 0
        #expect(manager.activeDownloadCount == 0)

        manager.disableDownloadModeIfComplete()
        #expect(manager.isDownloadModeEnabled == false)
    }

    @Test("pauseDownload disables download mode when no active downloads remain")
    @MainActor
    func pauseDownloadDisablesModeWhenNoActiveDownloadsRemain() {
        let region = makeRegion(state: .downloading)
        let (manager, _) = makeManager(regions: [region])
        manager.isDownloadModeEnabled = true

        manager.pauseDownload(region)

        #expect(manager.activeDownloadCount == 0)
        #expect(manager.isDownloadModeEnabled == false)
    }

    @Test("deleteRegion disables download mode when last active region is removed")
    @MainActor
    func deleteRegionDisablesModeWhenLastRegionRemoved() async throws {
        let region = makeRegion(state: .downloading)
        let (manager, _) = makeManager(regions: [region])
        manager.isDownloadModeEnabled = true

        try await manager.deleteRegion(region)

        #expect(manager.regions.isEmpty)
        #expect(manager.activeDownloadCount == 0)
        #expect(manager.isDownloadModeEnabled == false)
    }
}

// MARK: - Test Double

/// Network policy mock for download lifecycle tests.
private final class LifecycleTrackingPolicy: NetworkBlockingPolicy {
    private(set) var activeDownloads: Set<UUID> = []
    private(set) var addActiveDownloadCallCount = 0
    private(set) var removeActiveDownloadCallCount = 0
    private(set) var lastAddedRegionID: UUID?
    private(set) var lastRemovedRegionID: UUID?

    var hasActiveDownloads: Bool { !activeDownloads.isEmpty }

    func addActiveDownload(regionID: UUID, bounds _: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {
        activeDownloads.insert(regionID)
        addActiveDownloadCallCount += 1
        lastAddedRegionID = regionID
    }

    func removeActiveDownload(regionID: UUID) {
        activeDownloads.remove(regionID)
        removeActiveDownloadCallCount += 1
        lastRemovedRegionID = regionID
    }

    private(set) var completedDownloads: Set<UUID> = []

    /// Tracks completion allowlisting for a region.
    ///
    /// - Parameters:
    ///   - regionID: Region identifier.
    ///   - bounds: Unused bounds.
    ///   - minZoom: Unused minimum zoom.
    ///   - maxZoom: Unused maximum zoom.
    func addCompletedDownload(regionID: UUID, bounds _: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {
        completedDownloads.insert(regionID)
    }

    /// Removes completion allowlisting for a region.
    ///
    /// - Parameter regionID: Region identifier.
    func removeCompletedDownload(regionID: UUID) {
        completedDownloads.remove(regionID)
    }
}
