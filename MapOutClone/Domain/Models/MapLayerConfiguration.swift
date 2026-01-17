import Foundation

/// User preferences for which map layers to display.
///
/// This configuration controls layer visibility at render time, not which
/// tiles are downloaded. Download styles always include all sources.
struct MapLayerConfiguration: Equatable, Hashable, Codable {
    /// Whether contour lines are visible on the map.
    var contoursEnabled: Bool = true

    /// Whether hillshade terrain shading is visible.
    var hillshadeEnabled: Bool = true

    /// A stable string key for caching style files per configuration.
    ///
    /// Format: "c{0|1}_h{0|1}" where 1=enabled, 0=disabled.
    var cacheKey: String {
        "c\(contoursEnabled ? 1 : 0)_h\(hillshadeEnabled ? 1 : 0)"
    }

    /// Checks whether a specific overlay is enabled in this configuration.
    ///
    /// - Parameter overlay: The overlay to check.
    /// - Returns: Whether the overlay should be included in the style.
    func isEnabled(_ overlay: StyleOverlay) -> Bool {
        switch overlay.overlayID {
        case "contours":
            return contoursEnabled
        case "hillshade":
            return hillshadeEnabled
        default:
            return true // Future overlays default to enabled
        }
    }
}
