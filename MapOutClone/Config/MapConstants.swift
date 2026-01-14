import Foundation

/// Map configuration constants used across the app.
/// These are separated from MapView to allow use in pure logic code without MapLibre dependency.
enum MapConstants {
    /// Maximum zoom level allowed for map viewing.
    /// With overzoom enabled, tiles will scale up beyond their native resolution.
    static let maxOnlineZoomLevel: Double = 17

    /// Maximum zoom level for downloaded offline regions.
    static let maxOfflineZoomLevel: Double = 17

    /// Zoom level threshold at which the grayscale overlay activates.
    /// When zoom exceeds this level without offline data, non-downloaded areas appear desaturated.
    static let grayscaleThresholdZoom: Double = 10
}
