import Foundation

// MARK: - Unified Style Building

extension StyleJSONBuilder {
    /// Creates a style by combining a base with overlays.
    ///
    /// This is the unified entry point that replaces separate raster/vector paths.
    ///
    /// - Parameters:
    ///   - base: The base style (raster or vector).
    ///   - overlays: Overlays to add to the style.
    ///   - configuration: Layer visibility configuration.
    ///   - includeAllForDownload: If true, ignores configuration and includes all layers.
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildStyle(
        base: StyleBase,
        overlays: [StyleOverlay],
        configuration: MapLayerConfiguration,
        includeAllForDownload: Bool
    ) throws -> Data {
        var styleDict: [String: Any]

        // 1. Create or parse base style
        switch base {
        case let .raster(tileURL, name):
            styleDict = createRasterBaseStyle(tileURL: tileURL, name: name)
        case let .vector(data):
            guard let parsed = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw StyleResolutionError.styleGenerationFailed(reason: "Invalid base style JSON")
            }

            // Inject base layers only for render path, not download
            // Base layers reference bundled MBTiles (zoom 0-6) which can't be fetched during download
            if includeAllForDownload {
                styleDict = parsed
            } else {
                styleDict = BaseLayerInjector.injectBaseLayers(
                    into: parsed,
                    sourceID: BundledTilesConfig.vectorSourceID,
                    baseSourceID: BundledTilesConfig.baseSourceID
                )

                // Add the base source to the style JSON so MapLibre can load tiles
                // This must be in the JSON (not added programmatically) for layers to render
                if let baseSource = BundledTilesConfig.baseSourceJSON {
                    var sources = styleDict["sources"] as? [String: Any] ?? [:]
                    sources[BundledTilesConfig.baseSourceID] = baseSource
                    styleDict["sources"] = sources
                }
            }
        }

        // 1.5. Replace remote glyphs URL with local bundle path (vector styles only)
        // Raster styles don't have a glyphs property - only vector styles need fonts
        if case .vector = base, let localGlyphsURL = BundledFontsConfig.localGlyphsURLTemplate {
            styleDict["glyphs"] = localGlyphsURL
        }

        // 2. Add overlay sources and layers
        var sources = styleDict["sources"] as? [String: Any] ?? [:]
        var layers = styleDict["layers"] as? [[String: Any]] ?? []

        for overlay in overlays {
            let shouldIncludeLayers = includeAllForDownload || configuration.isEnabled(overlay)

            // Always include source (for cache hits)
            if let sourceJSON = overlay.sourceJSON() {
                sources[overlay.sourceID.identifier] = sourceJSON
            }

            // Conditionally include layers
            if shouldIncludeLayers {
                layers.append(contentsOf: overlay.layersJSON())
            }
        }

        styleDict["sources"] = sources
        styleDict["layers"] = layers

        return try JSONSerialization.data(
            withJSONObject: styleDict,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    /// Creates the base dictionary for a raster style.
    ///
    /// - Parameters:
    ///   - tileURL: The URL template for raster tiles.
    ///   - name: The style name.
    /// - Returns: A dictionary representing the base raster style.
    static func createRasterBaseStyle(tileURL: String, name: String) -> [String: Any] {
        [
            "version": 8,
            "name": name,
            "sources": [
                SourceID.rasterTiles.identifier: [
                    "type": "raster",
                    "tiles": [tileURL],
                    "tileSize": 256,
                    "minzoom": 0,
                    "maxzoom": 17,
                ],
            ],
            "layers": [
                [
                    "id": "raster-layer",
                    "type": "raster",
                    "source": SourceID.rasterTiles.identifier,
                    "minzoom": 0,
                    "maxzoom": 22,
                ],
            ],
        ]
    }
}
