// MapOutClone/Domain/Services/TrailProviders/OpenFreeMapTrailProvider.swift

/// Trail provider using OpenFreeMap vector tiles with OpenMapTiles schema.
///
/// ## Data Source
/// OpenFreeMap provides free vector tiles following the OpenMapTiles schema.
/// URL: https://openfreemap.org/
///
/// ## Available Attributes (transportation layer)
/// - `class`: Road classification (path, track, etc.)
/// - `subclass`: Specific type (path, footway, cycleway, bridleway, track)
/// - `surface`: Paved or unpaved
/// - `foot`: Access permission for pedestrians (yes/no/designated/permissive)
/// - `bicycle`: Access permission for cyclists
/// - `horse`: Access permission for horse riders
/// - `mtb_scale`: Mountain bike difficulty (when tagged)
///
/// ## NOT Available
/// - `sac_scale`: Hiking difficulty grades (only in MapTiler Outdoor)
/// - Route relations (`route=hiking`, `route=bicycle`)
/// - Piste/ski data
/// - Trail names (separate `transportation_name` layer)
/// - Distance, elevation, or computed properties
///
/// ## Interpretation
/// Filters show "where you CAN do X" not "designated X routes."
/// A forest road may appear in hiking, cycling, AND horse layers.
struct OpenFreeMapTrailProvider: TrailTileProviding {
    var tileSourceURL: String { "https://tiles.openfreemap.org/planet" }
    var sourceLayer: String { "transportation" }

    /// Identity extraction strategies for rendered OpenMapTiles features.
    ///
    /// OpenMapTiles commonly exposes the OSM id as `osm_id` and the type as
    /// `osm_type`.
    ///
    /// We intentionally do not fall back to generic `id`/`type` keys because
    /// those keys are not guaranteed to represent stable OSM identity across
    /// styles/encoders. Failing closed avoids false trail matches.
    var featureIdentityStrategies: [TrailFeatureIdentityExtractionStrategy] {
        [
            TrailFeatureIdentityExtractionStrategy(
                idKeys: ["osm_id"],
                typeKeys: ["osm_type"],
                defaultType: .way
            ),
        ]
    }

    /// Filter for hiking trails: paths where foot access is allowed.
    ///
    /// Includes: path, footway, bridleway, steps, pedestrian subclasses
    /// Also includes track and service class roads (common hiking routes)
    /// Excludes: paths where foot=no
    func hikingFilter() -> [Any] {
        [
            "all",
            ["!=", ["get", "foot"], "no"],
            [
                "any",
                ["in", ["get", "subclass"], ["literal", ["path", "footway", "bridleway", "steps", "pedestrian"]]],
                ["==", ["get", "class"], "track"],
                ["==", ["get", "class"], "service"],
            ],
        ]
    }

    /// Filter for cycling trails: paths where bicycle access is allowed.
    ///
    /// Includes: path, cycleway subclasses
    /// Also includes track and service class roads
    /// Excludes: paths where bicycle=no
    func cyclingFilter() -> [Any] {
        [
            "all",
            ["!=", ["get", "bicycle"], "no"],
            [
                "any",
                ["in", ["get", "subclass"], ["literal", ["path", "cycleway"]]],
                ["==", ["get", "class"], "track"],
                ["==", ["get", "class"], "service"],
            ],
        ]
    }

    /// Filter for horse trails: paths where horse access is allowed.
    ///
    /// Includes: path, bridleway subclasses
    /// Also includes track and service class roads
    /// Excludes: paths where horse=no
    func horseFilter() -> [Any] {
        [
            "all",
            ["!=", ["get", "horse"], "no"],
            [
                "any",
                ["in", ["get", "subclass"], ["literal", ["path", "bridleway"]]],
                ["==", ["get", "class"], "track"],
                ["==", ["get", "class"], "service"],
            ],
        ]
    }

    /// Ski filter not supported - OpenMapTiles has no piste data.
    func skiFilter() -> [Any]? { nil }
}
