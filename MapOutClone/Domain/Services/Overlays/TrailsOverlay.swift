// MapOutClone/Domain/Services/Overlays/TrailsOverlay.swift
import Foundation

/// Displays activity-based trail overlays (hiking, cycling, horse, ski).
///
/// Uses provider pattern to allow swapping data sources:
/// - Current: `OpenFreeMapTrailProvider` (access tags, no ski)
/// - Future: `DIYTrailProvider` (route relations, full ski support)
///
/// ## Data Source: OpenFreeMap (OpenMapTiles schema)
///
/// ### Available Attributes (transportation layer):
/// - `class`: Road classification (path, track, etc.)
/// - `subclass`: Specific type (path, footway, cycleway, bridleway, track)
/// - `surface`: Paved or unpaved
/// - `foot`: Access permission for pedestrians (yes/no/designated)
/// - `bicycle`: Access permission for cyclists
/// - `horse`: Access permission for horse riders
/// - `mtb_scale`: Mountain bike difficulty (when tagged)
///
/// ### NOT Available:
/// - `sac_scale`: Hiking difficulty grades
/// - Route relations (`route=hiking`, `route=bicycle`)
/// - Piste/ski data
/// - Trail names (in separate `transportation_name` layer)
/// - Distance, elevation, or other computed properties
///
/// ### Selection Behavior:
/// - User toggles select **which filter criteria** to include paths
/// - A path matching ANY enabled filter is shown **once** (not duplicated)
/// - Hiking toggle: Include paths where `foot` access is allowed
/// - Cycling toggle: Include paths where `bicycle` access is allowed
/// - Horse toggle: Include paths where `horse` access is allowed
/// - Ski toggle: Include piste routes (requires DIY tiles)
///
/// ### Example:
/// If user enables Hiking + Cycling:
/// - A bridleway (foot=yes, bicycle=no) → shown (matches hiking)
/// - A track (foot=yes, bicycle=yes) → shown **once** (matches both)
/// - A footway (foot=designated, bicycle=no) → shown (matches hiking)
struct TrailsOverlay: StyleOverlay {
    let provider: TrailTileProviding
    let configuration: MapLayerConfiguration

    var overlayID: String { "trails" }
    var sourceID: SourceID { .trails }

    /// Single layer for all trails - avoids duplicate rendering.
    var layerIDs: [LayerID] { [.trails] }

    var requiresProgrammaticSource: Bool { false }

    /// Returns the vector source JSON for trail tiles.
    func sourceJSON() -> [String: Any]? {
        [
            "type": "vector",
            "url": provider.tileSourceURL,
        ]
    }

    /// Returns a single layer definition with combined filter for all enabled activities.
    func layersJSON() -> [[String: Any]] {
        [trailsLayer()]
    }

    // MARK: - Private

    /// Single layer with combined filter for all enabled activity types.
    private func trailsLayer() -> [String: Any] {
        [
            "id": LayerID.trails.identifier,
            "type": "line",
            "source": SourceID.trails.identifier,
            "source-layer": provider.sourceLayer,
            "filter": combinedFilter(),
            "minzoom": MapConfig.trailDisplayMinZoom,
            "paint": [
                "line-color": "#E65100", // Orange for all trails
                "line-width": 2,
                "line-dasharray": [4, 2],
            ],
            "layout": [
                "line-cap": "round",
                "line-join": "round",
            ],
        ]
    }

    /// Combines enabled filters with OR logic.
    ///
    /// If hiking AND cycling enabled: ["any", hikingFilter, cyclingFilter]
    /// A path matching EITHER filter is shown once.
    private func combinedFilter() -> [Any] {
        var conditions: [[Any]] = []

        if configuration.hikingTrailsEnabled {
            conditions.append(provider.hikingFilter())
        }
        if configuration.cyclingTrailsEnabled {
            conditions.append(provider.cyclingFilter())
        }
        if configuration.horseTrailsEnabled {
            conditions.append(provider.horseFilter())
        }
        if configuration.skiTrailsEnabled, let skiFilter = provider.skiFilter() {
            conditions.append(skiFilter)
        }

        // If no conditions, return a filter that matches nothing
        guard !conditions.isEmpty else {
            return ["==", ["get", "subclass"], "__never_match__"]
        }

        // Single condition: use it directly
        if conditions.count == 1 {
            return conditions[0]
        }

        // Multiple conditions: combine with "any" (OR logic)
        var anyFilter: [Any] = ["any"]
        anyFilter.append(contentsOf: conditions)
        return anyFilter
    }
}
