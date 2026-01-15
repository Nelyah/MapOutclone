import CoreLocation

/// Default values and constants for map configuration.
///
/// Centralizes default coordinates, zoom levels, and other map-related
/// constants used throughout the app.
enum MapDefaults {
    // MARK: - Default Location (Switzerland)

    /// Default center coordinate for the map (Switzerland).
    static let defaultCenter = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)

    /// Default latitude for the map center.
    static let defaultLatitude: Double = 46.8

    /// Default longitude for the map center.
    static let defaultLongitude: Double = 8.2

    // MARK: - Zoom Levels

    /// Default initial zoom level when opening the map.
    static let initialZoom: Double = 8

    /// Maximum zoom level for online (non-downloaded) map viewing.
    /// Zoom levels beyond this require downloading the region for offline use.
    static let maxOnlineZoom: Double = 10

    /// Maximum zoom level for offline/downloaded map viewing.
    static let maxOfflineZoom: Double = 17

    // MARK: - Grid Display Zoom Levels

    /// Minimum zoom level for displaying the download grid.
    static let minGridDisplayZoom: Int = 8

    /// Maximum zoom level for displaying the download grid.
    static let maxGridDisplayZoom: Int = 13
}
