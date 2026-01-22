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

    /// Whether hiking trails are visible (filter includes foot-accessible paths).
    var hikingTrailsEnabled: Bool = false

    /// Whether cycling trails are visible (filter includes bicycle-accessible paths).
    var cyclingTrailsEnabled: Bool = false

    /// Whether horse trails are visible (filter includes horse-accessible paths).
    var horseTrailsEnabled: Bool = false

    /// Whether ski trails are visible (requires DIY tiles - hidden in UI for now).
    var skiTrailsEnabled: Bool = false

    /// True if any trail filter is enabled.
    ///
    /// Used to determine if the trails overlay should be included in the style.
    /// Individual toggles control which filters are combined into the single layer.
    var anyTrailsEnabled: Bool {
        hikingTrailsEnabled || cyclingTrailsEnabled || horseTrailsEnabled || skiTrailsEnabled
    }

    /// A stable string key for caching style files per configuration.
    ///
    /// Format: "c{0|1}_h{0|1}_hk{0|1}_cy{0|1}_hr{0|1}_sk{0|1}" where 1=enabled, 0=disabled.
    var cacheKey: String {
        "c\(contoursEnabled ? 1 : 0)_h\(hillshadeEnabled ? 1 : 0)" +
            "_hk\(hikingTrailsEnabled ? 1 : 0)_cy\(cyclingTrailsEnabled ? 1 : 0)" +
            "_hr\(horseTrailsEnabled ? 1 : 0)_sk\(skiTrailsEnabled ? 1 : 0)"
    }

    /// Checks whether a specific overlay is enabled in this configuration.
    ///
    /// - Parameter overlay: The overlay to check.
    /// - Returns: Whether the overlay should be included in the style.
    func isEnabled(_ overlay: StyleOverlay) -> Bool {
        switch overlay.overlayID {
        case "contours":
            contoursEnabled
        case "hillshade":
            hillshadeEnabled
        case "trails":
            anyTrailsEnabled
        default:
            true // Future overlays default to enabled
        }
    }
}
