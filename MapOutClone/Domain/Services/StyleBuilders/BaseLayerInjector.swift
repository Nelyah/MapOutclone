import Foundation

/// Injects duplicate base layers for offline rendering using bundled MBTiles.
///
/// When using bundled MBTiles for zoom levels 0-6 and online tiles for 7+,
/// each layer that references the online source needs a duplicate "base" layer
/// that references the bundled source. This injector creates those duplicates
/// while preserving filters, paint properties, and adjusting zoom constraints.
///
/// ## Overzooming Behavior (Golden Rule)
///
/// If online tiles are unavailable (blocked in offline mode), base layers
/// continue rendering by overzooming the last available tile (zoom 6).
/// This ensures the map is NEVER blank - we always show something.
///
/// ## Usage in Render Path Only
///
/// This should only be applied in the render style path, not the download path.
/// During downloads, we don't want base layers because:
/// 1. The download uses online tiles only (zoom 7+)
/// 2. Base layers reference local mbtiles which can't be downloaded
///
/// ## Layer Ordering
///
/// Base layers are inserted immediately before their corresponding original layer.
/// When online tiles load, they render on top of the overzoomed base tiles.
enum BaseLayerInjector {
    /// The zoom level where bundled tiles end and online tiles begin.
    ///
    /// Bundled MBTiles contain tiles for zoom 0-6.
    /// Online tiles are fetched for zoom 7+.
    /// Base layers overzoom beyond this if online tiles are unavailable.
    static let zoomBoundary = 6

    /// Injects base layers for offline rendering at low zoom levels.
    ///
    /// For each layer that references `sourceID`, creates a duplicate layer with:
    /// - ID suffixed with "-base"
    /// - Source changed to `baseSourceID`
    /// - maxzoom set to `zoomBoundary`
    ///
    /// The original layer gets minzoom set to `zoomBoundary + 1`.
    /// The original source also gets minzoom set to `zoomBoundary + 1`.
    ///
    /// - Parameters:
    ///   - style: The style dictionary to modify.
    ///   - sourceID: The source ID to create base layers for.
    ///   - baseSourceID: The base source ID that base layers should reference.
    /// - Returns: The modified style dictionary with base layers injected.
    static func injectBaseLayers(
        into style: [String: Any],
        sourceID: String,
        baseSourceID: String
    ) -> [String: Any] {
        var modifiedStyle = style

        // Modify the original source to start at zoom 7
        if var sources = style["sources"] as? [String: Any],
           var vectorSource = sources[sourceID] as? [String: Any]
        {
            vectorSource["minzoom"] = zoomBoundary + 1
            sources[sourceID] = vectorSource
            modifiedStyle["sources"] = sources
        }

        // Process layers
        guard let layers = style["layers"] as? [[String: Any]] else {
            return modifiedStyle
        }

        var newLayers: [[String: Any]] = []

        for var layer in layers {
            guard let layerSource = layer["source"] as? String,
                  layerSource == sourceID
            else {
                // Layer doesn't reference our source - keep as-is
                newLayers.append(layer)
                continue
            }

            // Create base layer pointing to bundled MBTiles source
            // NO maxzoom set - allows overzooming when online tiles unavailable
            var baseLayer = layer
            let layerID = layer["id"] as? String ?? "unknown"
            baseLayer["id"] = "\(layerID)-base"
            baseLayer["source"] = baseSourceID
            // Remove any existing maxzoom to enable overzooming
            baseLayer.removeValue(forKey: "maxzoom")
            newLayers.append(baseLayer)

            // Original layer becomes online layer (zoom 7+)
            let existingMinZoom = layer["minzoom"] as? Int ?? 0
            layer["minzoom"] = max(zoomBoundary + 1, existingMinZoom)
            newLayers.append(layer)
        }

        modifiedStyle["layers"] = newLayers
        return modifiedStyle
    }
}
