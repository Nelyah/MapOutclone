import Foundation

/// Represents a region currently being downloaded for network filtering.
/// Used by OfflineNetworkBlocker to determine which tile requests to allow.
struct ActiveDownloadRegion: Hashable {
    /// Unique identifier for the region.
    let regionID: UUID

    /// Geographic bounds of the region.
    let bounds: CoordinateBounds

    /// Minimum zoom level for the download.
    let minZoom: Int

    /// Maximum zoom level for the download.
    let maxZoom: Int

    /// Checks if a tile at the given coordinates should be allowed.
    ///
    /// - Parameters:
    ///   - tileX: X coordinate of the tile
    ///   - tileY: Y coordinate of the tile
    ///   - zoom: Zoom level of the tile
    /// - Returns: True if the tile intersects this region's bounds and is within zoom range.
    func allowsTile(tileX: Int, tileY: Int, zoom: Int) -> Bool {
        guard zoom >= minZoom && zoom <= maxZoom else { return false }
        let tileBounds = GridCell(tileX: tileX, tileY: tileY, zoom: zoom).bounds
        return bounds.intersects(tileBounds)
    }
}
