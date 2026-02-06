import CoreLocation
import Foundation

/// Pure logic service for calculating grayscale overlay state and geometry.
/// This service determines when to show the desaturation overlay and which
/// regions should be "cut out" (shown in full color) as downloaded areas.
enum GrayscaleOverlayService {
    /// Determines whether the grayscale overlay should be shown.
    ///
    /// The overlay is shown when:
    /// - User is in download mode (selecting regions to download), OR
    /// - Current zoom level exceeds the grayscale threshold (typically zoom > 10)
    ///
    /// - Parameters:
    ///   - currentZoom: The current map zoom level
    ///   - isInDownloadMode: Whether the user is in the download/selection UI
    ///   - grayscaleThreshold: The zoom level at which grayscale activates (default from MapConfig)
    /// - Returns: True if the grayscale overlay should be visible
    static func shouldShowGrayscale(
        currentZoom: Double,
        isInDownloadMode: Bool,
        grayscaleThreshold: Double = MapConfig.grayscaleThreshold
    ) -> Bool {
        isInDownloadMode || currentZoom > grayscaleThreshold
    }

    /// Calculates which downloaded regions should be "cut out" from the grayscale overlay.
    ///
    /// Only regions that:
    /// 1. Are completely downloaded (state == .complete)
    /// 2. Intersect with the visible bounds
    ///
    /// will be returned as cutout regions. Cutouts are shown regardless of the
    /// current zoom level, since a downloaded region represents available offline data.
    ///
    /// - Parameters:
    ///   - visibleBounds: The currently visible map bounds
    ///   - currentZoom: The current map zoom level (unused, kept for API compatibility)
    ///   - downloadedRegions: All offline regions (will be filtered to complete ones)
    ///   - style: Optional style filter. When provided, only matching style regions are considered.
    /// - Returns: Array of bounds representing regions that should show in full color
    static func calculateCutoutRegions(
        visibleBounds: CoordinateBounds,
        currentZoom _: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle? = nil
    ) -> [CoordinateBounds] {
        downloadedRegions
            .filter { region in
                // Only include complete downloads
                guard region.state == .complete else { return false }

                // If style is specified, only include matching style regions
                if let style, region.style != style { return false }

                // Only include regions that intersect with visible bounds
                return visibleBounds.intersects(region.bounds)
            }
            .map(\.bounds)
    }

    /// Checks if a specific location has offline data at the given zoom level.
    ///
    /// - Parameters:
    ///   - coordinate: The coordinate to check
    ///   - currentZoom: The current zoom level
    ///   - downloadedRegions: All offline regions
    ///   - style: Optional style filter. When provided, only matching style regions are considered.
    /// - Returns: True if offline data covers this location at this zoom level
    static func hasOfflineData(
        at coordinate: CoordinateBounds.Coordinate,
        currentZoom: Double,
        downloadedRegions: [OfflineRegion],
        style: MapStyle? = nil
    ) -> Bool {
        let zoomInt = Int(currentZoom)
        return downloadedRegions.contains { region in
            region.state == .complete &&
                (style == nil || region.style == style) &&
                zoomInt >= region.minZoom &&
                zoomInt <= region.maxZoom &&
                region.bounds.contains(coordinate.clLocationCoordinate)
        }
    }
}
