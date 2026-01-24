import Foundation

/// Mock implementation of NetworkBlockingPolicy for unit testing.
/// Allows testing code that controls network blocking without requiring MapLibre.
final class MockNetworkBlockingPolicy: NetworkBlockingPolicy {
    /// Tracks how many times isBlockingEnabled was set.
    private(set) var setBlockingEnabledCallCount: Int = 0

    /// Records the last value set on isBlockingEnabled.
    private(set) var lastBlockingEnabledValue: Bool?

    /// Whether network blocking is currently enabled.
    var isBlockingEnabled: Bool = true {
        didSet {
            setBlockingEnabledCallCount += 1
            lastBlockingEnabledValue = isBlockingEnabled
        }
    }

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
    func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) {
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
        setBlockingEnabledCallCount = 0
        lastBlockingEnabledValue = nil
        activeDownloads.removeAll()
        addActiveDownloadCallCount = 0
        removeActiveDownloadCallCount = 0
        lastAddedRegionID = nil
        lastRemovedRegionID = nil
        isBlockingEnabled = true
    }
}

extension MockNetworkBlockingPolicy {
    /// Convenience property to check if blocking was ever toggled.
    var wasToggled: Bool {
        setBlockingEnabledCallCount > 0
    }
}
