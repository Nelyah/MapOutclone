// MapOutClone/Domain/Protocols/TrailTileProviding.swift

/// Protocol for trail tile providers - allows swapping OpenFreeMap for DIY tiles later.
///
/// ## Current Provider: OpenFreeMapTrailProvider
/// Uses access tags from OpenMapTiles transportation layer to filter by activity.
///
/// ## Future: DIYTrailProvider
/// Will use proper route relations (`route=hiking`, `route=bicycle`, `piste:type`).
protocol TrailTileProviding {
    /// Vector tile source URL (e.g., "https://tiles.openfreemap.org/planet").
    var tileSourceURL: String { get }

    /// The source layer containing trail data (e.g., "transportation").
    var sourceLayer: String { get }

    /// MapLibre filter expression for hiking trails.
    ///
    /// ## OpenFreeMap Implementation:
    /// Filters paths where `foot` access is not "no" - shows where walking is permitted.
    /// NOT the same as designated hiking routes.
    func hikingFilter() -> [Any]

    /// MapLibre filter expression for cycling trails.
    ///
    /// ## OpenFreeMap Implementation:
    /// Filters paths where `bicycle` access is not "no".
    func cyclingFilter() -> [Any]

    /// MapLibre filter expression for horse trails.
    ///
    /// ## OpenFreeMap Implementation:
    /// Filters paths where `horse` access is not "no".
    func horseFilter() -> [Any]

    /// MapLibre filter expression for ski routes (nil if not supported).
    ///
    /// ## OpenFreeMap Implementation:
    /// Returns nil - OpenMapTiles has no piste data.
    func skiFilter() -> [Any]?

    /// Provider-declared extraction strategies for rendered trail identity.
    ///
    /// Strategies are ordered by preference and map rendered attributes to
    /// canonical OSM `id + type` identity values.
    var featureIdentityStrategies: [TrailFeatureIdentityExtractionStrategy] { get }

    /// Extracts canonical trail identities from rendered-feature attributes.
    ///
    /// - Parameter renderedFeature: MapLibre-free rendered-feature DTO.
    /// - Returns: Identity candidates derived from provider strategies.
    func extractTrailIdentities(from renderedFeature: RenderedFeatureAttributes) -> [TrailFeatureIdentity]
}

extension TrailTileProviding {
    /// Default strategy-driven implementation for identity extraction.
    ///
    /// - Parameter renderedFeature: MapLibre-free rendered-feature DTO.
    /// - Returns: De-duplicated identities in strategy order.
    func extractTrailIdentities(from renderedFeature: RenderedFeatureAttributes) -> [TrailFeatureIdentity] {
        var identities: [TrailFeatureIdentity] = []
        var seenIdentities: Set<TrailFeatureIdentity> = []

        for strategy in featureIdentityStrategies {
            guard let id = renderedFeature.firstInt64Value(for: strategy.idKeys) else {
                continue
            }

            let parsedType = renderedFeature
                .firstStringValue(for: strategy.typeKeys)
                .flatMap(TrailFeatureType.normalized(from:))
            let identity = TrailFeatureIdentity(
                id: id,
                featureType: parsedType ?? strategy.defaultType
            )

            if seenIdentities.insert(identity).inserted {
                identities.append(identity)
            }
        }

        return identities
    }
}
