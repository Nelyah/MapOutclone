import Foundation

#if !UNIT_TESTS
    import MapLibre
    import os
#endif

/// Adds the bundled MBTiles source for offline base tiles at zoom levels 0-6.
///
/// This modifier adds a vector tile source that references a local MBTiles file.
/// The source cannot be included in the style JSON because `mbtiles://` URLs
/// cannot be fetched during offline pack downloads - they would cause download failures.
///
/// The base layers that reference this source are already defined in the style JSON
/// (with `-base` suffix), they just need this source to be available at runtime.
struct MBTilesSourceModifier: PostLoadModifier {
    var reason: String {
        "mbtiles:// URLs cannot be fetched during offline pack downloads"
    }

    var affectedLayers: [LayerID] {
        // This modifier only adds a source; the layers referencing it are in the style JSON
        []
    }

    #if !UNIT_TESTS
        func applyAfterLoad(to style: MLNStyle) {
            guard let config = BundledTilesConfig.mbtilesConfig else {
                AppLogger.map.warning("📦 No bundled MBTiles available - skipping")
                return
            }

            // Idempotent: skip if already added (source is now in style JSON)
            guard style.source(withIdentifier: config.sourceID) == nil else {
                return
            }

            // Fallback: add source programmatically if not in JSON
            // This should rarely happen since we now embed the source in style JSON
            AppLogger.map.notice("📦 Adding MBTiles source programmatically (fallback)")
            let mbtilesSource = MLNVectorTileSource(
                identifier: config.sourceID,
                configurationURL: config.mbtilesURL
            )
            style.addSource(mbtilesSource)

            // Count how many layers reference this source (for logging)
            let baseLayerCount = style.layers.filter { layer in
                guard let vectorLayer = layer as? MLNVectorStyleLayer else { return false }
                return vectorLayer.sourceIdentifier == config.sourceID
            }.count

            AppLogger.map.notice(
                "📦 Added bundled MBTiles source: \(config.sourceID) (\(baseLayerCount) layers use it)"
            )
        }
    #endif
}

#if !UNIT_TESTS
    extension MBTilesSourceModifier: MapStyleRuntimeApplying {}
#endif
