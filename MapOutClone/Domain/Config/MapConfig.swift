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

    /// Tiny inward inset used for offline pack/download bounds.
    ///
    /// MapLibre's offline region intersection is inclusive on boundaries. Insetting
    /// avoids accidentally including edge-touching neighbor tiles while preserving
    /// effective coverage of the selected tile pyramid.
    static let offlineBoundsInsetEpsilon: Double = 1e-9
}
