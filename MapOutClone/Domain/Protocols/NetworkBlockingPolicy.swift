import Foundation

/// Protocol for controlling network blocking during offline map operations.
///
/// Network access is controlled per-region: only tiles within actively downloading
/// regions are allowed through. This abstracts the mechanism to enable:
/// - Dependency injection for testability
/// - Decoupling ViewModels from the concrete blocking implementation
protocol NetworkBlockingPolicy {
    /// Registers a region as actively downloading.
    /// Tile requests within this region's bounds and zoom range will be allowed.
    ///
    /// - Parameters:
    ///   - regionID: Unique identifier for the region
    ///   - bounds: Geographic bounds of the region
    ///   - minZoom: Minimum zoom level for the download
    ///   - maxZoom: Maximum zoom level for the download
    func addActiveDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int)

    /// Removes a region from the active download set.
    /// Tile requests for this region will be blocked after removal.
    ///
    /// - Parameter regionID: Unique identifier for the region to remove
    func removeActiveDownload(regionID: UUID)

    /// Whether any downloads are currently active.
    var hasActiveDownloads: Bool { get }

    /// Legacy hook for completion bookkeeping.
    ///
    /// Root policy is fail-closed: completed downloads do not bypass network
    /// blocking. Implementations may keep this as a no-op.
    ///
    /// - Parameters:
    ///   - regionID: Unique identifier for the region.
    ///   - bounds: Geographic bounds of the region.
    ///   - minZoom: Minimum zoom level included in the download.
    ///   - maxZoom: Maximum zoom level included in the download.
    func addCompletedDownload(regionID: UUID, bounds: CoordinateBounds, minZoom: Int, maxZoom: Int)

    /// Removes completion bookkeeping for a region.
    ///
    /// - Parameter regionID: Unique identifier for the region.
    func removeCompletedDownload(regionID: UUID)
}

extension NetworkBlockingPolicy {
    /// Default no-op implementation for policies that only track active downloads.
    func addCompletedDownload(
        regionID _: UUID,
        bounds _: CoordinateBounds,
        minZoom _: Int,
        maxZoom _: Int
    ) {}

    /// Default no-op implementation for policies that only track active downloads.
    func removeCompletedDownload(regionID _: UUID) {}
}
