import CoreLocation

/// Single source of truth for all map configuration constants.
///
/// This enum consolidates all map-related configuration that was previously
/// scattered across MapConstants, MapDefaults, and GrayscaleOverlayService.
/// All components should reference this file for map configuration values.
enum MapConfig {
    // MARK: - Default Location (Switzerland)

    /// Default center coordinate for the map.
    static let defaultCenter = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)

    /// Default initial zoom level when opening the map.
    static let initialZoom: Double = 8

    // MARK: - Zoom Limits

    /// Maximum zoom level for the map view.
    /// With overzoom enabled, tiles will scale up beyond their native resolution.
    static let maxMapZoom: Double = 17

    /// Maximum zoom level for offline/downloaded regions.
    static let maxOfflineDownloadZoom: Double = 17

    // MARK: - Grayscale Overlay

    /// Zoom level threshold at which the grayscale overlay activates.
    /// When zoom exceeds this level without offline data, non-downloaded areas appear desaturated.
    static let grayscaleThreshold: Double = 10

    // MARK: - Overlay Visibility

    /// Minimum zoom level where contour line and index layers become visible.
    ///
    /// Keeping contours hidden at coarse zooms avoids visual clutter and matches
    /// the intended "detail appears when zoomed in" behavior.
    static let contourLineDisplayMinZoom: Int = 14

    /// Minimum zoom level where contour elevation labels become visible.
    ///
    /// Labels appear slightly later than lines to preserve readability.
    static let contourLabelDisplayMinZoom: Int = 14

    /// Minimum zoom level where trail overlays are visible and tappable.
    ///
    /// This single source of truth is shared by both style-layer `minzoom` and
    /// tap hit-testing gates to keep interaction behavior aligned with rendering.
    static let trailDisplayMinZoom: Double = 12

    /// Tiny inward inset used for offline pack/download bounds.
    ///
    /// MapLibre's offline region intersection is inclusive on boundaries. Insetting
    /// avoids accidentally including edge-touching neighbor tiles while preserving
    /// effective coverage of the selected tile pyramid.
    static let offlineBoundsInsetEpsilon: Double = 1e-9
}
