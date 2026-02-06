import Foundation

/// Mock implementation of NetworkBlockingPolicy for unit testing.
/// Allows testing code that controls network blocking without requiring MapLibre.
final class MockNetworkBlockingPolicy: NetworkBlockingPolicy {
    // MARK: - Active Download Tracking

    /// Track active downloads for testing.
    private(set) var activeDownloads: Set<UUID> = []

    /// Tracks how many times addActiveDownload was called.
    private(set) var addActiveDownloadCallCount = 0

    /// Tracks how many times removeActiveDownload was called.
    private(set) var removeActiveDownloadCallCount = 0

    /// The last region ID passed to addActiveDownload.
    private(set) var lastAddedRegionID: UUID?

    /// The last region ID passed to removeActiveDownload.
    private(set) var lastRemovedRegionID: UUID?

    /// Registers a region as actively downloading.
    func addActiveDownload(regionID: UUID, bounds _: CoordinateBounds, minZoom _: Int, maxZoom _: Int) {
        activeDownloads.insert(regionID)
        addActiveDownloadCallCount += 1
        lastAddedRegionID = regionID
    }

    /// Removes a region from the active download set.
    func removeActiveDownload(regionID: UUID) {
        activeDownloads.remove(regionID)
        removeActiveDownloadCallCount += 1
        lastRemovedRegionID = regionID
    }

    /// Whether any downloads are currently active.
    var hasActiveDownloads: Bool {
        !activeDownloads.isEmpty
    }

    /// Resets all tracking state for test isolation.
    func reset() {
        activeDownloads.removeAll()
        addActiveDownloadCallCount = 0
        removeActiveDownloadCallCount = 0
        lastAddedRegionID = nil
        lastRemovedRegionID = nil
    }
}
