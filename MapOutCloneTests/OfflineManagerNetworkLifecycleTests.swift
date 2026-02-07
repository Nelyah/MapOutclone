import CoreLocation
import Foundation
import Testing

@testable import MapOutClone

/// Integration tests for OfflineManager network policy lifecycle behavior.
@Suite("OfflineManager Network Lifecycle Tests")
struct OfflineManagerNetworkLifecycleTests {
    /// Creates a test manager with isolated storage and injected policy/fetcher dependencies.
    private func makeManager(
        networkPolicy: TrackingNetworkPolicy,
        styleDataFetcher: StyleDataFetching,
        tempDirectory: URL
    ) -> OfflineManager {
        let styleManager = MapStyleManager(
            styleFileManager: DefaultStyleFileManager(cacheDirectory: tempDirectory),
            contourProvider: ThunderforestContourProvider(),
            styleDataFetcher: styleDataFetcher,
            userDefaults: makeIsolatedUserDefaults()
        )

        let manager = OfflineManager(
            regionRepository: InMemoryOfflineRegionRepository(),
            trailRepository: FileTrailRepository(baseURL: tempDirectory),
            networkPolicy: networkPolicy,
            styleManager: styleManager
        )
        // Prevent leakage from shared MLNOfflineStorage into this test suite.
        manager.clearRegionsForTesting()
        return manager
    }

    /// Creates a dedicated UserDefaults suite so tests do not share persisted state.
    private func makeIsolatedUserDefaults() -> UserDefaults {
        let suiteName = "OfflineManagerNetworkLifecycleTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    /// Builds a region used in lifecycle tests.
    private func makeRegion(state: DownloadState = .pending) -> OfflineRegion {
        var region = OfflineRegion(
            name: "Lifecycle Region",
            style: .standard,
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0),
                northeast: CLLocationCoordinate2D(latitude: 46.2, longitude: 7.2)
            ),
            minZoom: 10,
            maxZoom: 12
        )
        region.state = state
        return region
    }

    @Test("downloadRegion unregisters active download when style URL resolution fails")
    func downloadRegionUnregistersOnStyleFailure() async {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let policy = TrackingNetworkPolicy()
        let manager = makeManager(
            networkPolicy: policy,
            styleDataFetcher: FailingStyleDataFetcher(),
            tempDirectory: tempDir
        )
        manager.isDownloadModeEnabled = true
        let region = makeRegion()

        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        do {
            try await manager.downloadRegion(region)
            Issue.record("Expected style URL resolution to fail")
        } catch {
            #expect(policy.addActiveDownloadCallCount == 1)
            #expect(policy.removeActiveDownloadCallCount == 1)
            #expect(!policy.activeDownloads.contains(region.id))
            #expect(manager.regions.first(where: { $0.id == region.id })?.state == .failed)
            #expect(manager.isDownloadModeEnabled == false)
        }
    }

    @Test("downloadRegion registers inset bounds with active download policy")
    func downloadRegionRegistersInsetBounds() async {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let policy = TrackingNetworkPolicy()
        let manager = makeManager(
            networkPolicy: policy,
            styleDataFetcher: FailingStyleDataFetcher(),
            tempDirectory: tempDir
        )
        manager.isDownloadModeEnabled = true
        let region = makeRegion()
        let expectedBounds = region.bounds.inset(by: MapConfig.offlineBoundsInsetEpsilon)

        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        do {
            try await manager.downloadRegion(region)
            Issue.record("Expected style URL resolution to fail")
        } catch {
            let capturedBounds = policy.boundsByRegionID[region.id]
            #expect(capturedBounds == expectedBounds)
        }
    }

    @Test("pauseDownload unregisters active download")
    func pauseDownloadUnregistersActiveDownload() {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let policy = TrackingNetworkPolicy()
        let manager = makeManager(
            networkPolicy: policy,
            styleDataFetcher: FailingStyleDataFetcher(),
            tempDirectory: tempDir
        )
        var region = makeRegion(state: .downloading)
        manager.addRegionForTesting(region)
        policy.addActiveDownload(
            regionID: region.id,
            bounds: region.bounds,
            minZoom: region.minZoom,
            maxZoom: region.maxZoom
        )

        manager.pauseDownload(region)

        #expect(policy.removeActiveDownloadCallCount == 1)
        #expect(!policy.activeDownloads.contains(region.id))
        region.state = .pending
        #expect(manager.regions.first(where: { $0.id == region.id })?.state == .pending)

        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("deleteRegion unregisters active download")
    func deleteRegionUnregistersActiveDownload() async throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let policy = TrackingNetworkPolicy()
        let manager = makeManager(
            networkPolicy: policy,
            styleDataFetcher: FailingStyleDataFetcher(),
            tempDirectory: tempDir
        )
        let region = makeRegion(state: .downloading)
        manager.addRegionForTesting(region)
        policy.addActiveDownload(
            regionID: region.id,
            bounds: region.bounds,
            minZoom: region.minZoom,
            maxZoom: region.maxZoom
        )

        try await manager.deleteRegion(region)

        #expect(policy.removeActiveDownloadCallCount == 1)
        #expect(!policy.activeDownloads.contains(region.id))

        try? FileManager.default.removeItem(at: tempDir)
    }

    @Test("updateRegion inserts missing region to support storage recovery")
    func updateRegionInsertsMissingRegion() {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let manager = makeManager(
            networkPolicy: TrackingNetworkPolicy(),
            styleDataFetcher: FailingStyleDataFetcher(),
            tempDirectory: tempDir
        )
        let region = makeRegion(state: .downloading)

        #expect(manager.regions.isEmpty)

        manager.updateRegion(region)

        #expect(manager.regions.count == 1)
        #expect(manager.regions.first?.id == region.id)

        try? FileManager.default.removeItem(at: tempDir)
    }
}

/// Style data fetcher that always fails, used to test error handling paths.
private final class FailingStyleDataFetcher: StyleDataFetching {
    /// Always throws to force style URL resolution failure paths.
    func fetchStyleData(from _: URL) async throws -> Data {
        throw StyleResolutionError.styleGenerationFailed(reason: "Intentional test failure")
    }
}

/// Tracks active download registration calls for network policy lifecycle assertions.
private final class TrackingNetworkPolicy: NetworkBlockingPolicy {
    /// Active download IDs registered by OfflineManager.
    private(set) var activeDownloads: Set<UUID> = []

    /// Captured bounds for each region ID.
    private(set) var boundsByRegionID: [UUID: CoordinateBounds] = [:]

    /// Number of times active downloads were registered.
    private(set) var addActiveDownloadCallCount = 0

    /// Number of times active downloads were unregistered.
    private(set) var removeActiveDownloadCallCount = 0

    /// Registers a region as actively downloading.
    func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {
        activeDownloads.insert(regionID)
        boundsByRegionID[regionID] = bounds
        addActiveDownloadCallCount += 1
    }

    /// Removes a region from active download tracking.
    func removeActiveDownload(regionID: UUID) {
        activeDownloads.remove(regionID)
        removeActiveDownloadCallCount += 1
    }

    /// Indicates whether any downloads remain active.
    var hasActiveDownloads: Bool {
        !activeDownloads.isEmpty
    }
}
