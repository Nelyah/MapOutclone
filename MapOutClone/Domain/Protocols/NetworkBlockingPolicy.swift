import Foundation

/// Protocol for controlling network blocking during offline map operations.
///
/// This abstracts the network blocking mechanism to enable:
/// - Dependency injection for testability
/// - Decoupling ViewModels from the concrete blocking implementation
protocol NetworkBlockingPolicy {
    /// Whether network blocking is currently enabled (legacy, kept for backward compat).
    ///
    /// When `true`, tile requests are blocked (offline-only mode).
    /// When `false`, all network requests are allowed (download mode).
    var isBlockingEnabled: Bool { get set }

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
}
