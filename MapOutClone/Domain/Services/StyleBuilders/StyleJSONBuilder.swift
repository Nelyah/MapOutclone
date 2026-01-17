import Foundation

/// Centralizes all MapLibre style JSON generation.
///
/// Provides consistent JSON structures for sources and layers across the app.
/// Uses type-safe `LayerID` and `SourceID` constants for identifier consistency.
enum StyleJSONBuilder {
    // MARK: - Contour Source & Layers

    /// Creates the contour vector source JSON for inclusion in style definitions.
    ///
    /// Uses TileJSON URL for proper MapLibre tile loading. TileJSON provides
    /// tile metadata and fixes tile cancellation issues compared to inline tiles.
    ///
    /// - Parameter provider: The contour tile provider configuration.
    /// - Returns: A dictionary representing the contour source.
    static func contourSourceJSON(using provider: ContourTileProviding) -> [String: Any] {
        [
            "type": "vector",
            "url": provider.tileJSONURL,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
        ]
    }

    /// Creates the contour layers JSON for inclusion in style definitions.
    ///
    /// Uses `LayerID` constants for consistent layer naming across the app.
    /// Layer structure based on MapTiler terrain style conventions:
    /// - `contour`: All contour lines (debug: blue, visible)
    /// - `contour_index`: Index contours (every 50m/100m)
    /// - `contour_label`: Elevation labels on index contours
    ///
    /// - Parameter provider: The contour tile provider configuration.
    /// - Returns: An array of layer dictionaries for the contour visualization.
    static func contourLayersJSON(using provider: ContourTileProviding) -> [[String: Any]] {
        [
            contourLineLayer(using: provider),
            contourIndexLayer(using: provider),
            contourLabelLayer(using: provider),
        ]
    }

    /// Builds the main contour line layer definition.
    private static func contourLineLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contour.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["!", ["in", ["get", "nth_line"], ["literal", [10, 5]]]],
            ],
            "paint": [
                "line-color": "rgba(0, 0, 255, 1)",
                "line-opacity": 1.0,
                "line-width": 2.0,
            ],
        ]
    }

    /// Builds the index contour line layer definition.
    private static func contourIndexLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contourIndex.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["in", ["get", "nth_line"], ["literal", [10, 5]]],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 50%)",
                "line-opacity": 0.5,
                "line-width": 1.2,
            ],
        ]
    }

    /// Builds the contour label layer definition.
    private static func contourLabelLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contourLabel.identifier,
            "type": "symbol",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom + 1,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["in", ["get", "nth_line"], ["literal", [10, 5]]],
            ],
            "layout": [
                "symbol-placement": "line",
                "text-field": ["concat", ["to-string", ["get", provider.elevationProperty]], "m"],
                "text-size": 10,
                "text-max-angle": 25,
                "text-font": ["literal", ["Open Sans Regular"]],
            ],
            "paint": [
                "text-color": "hsl(28, 30%, 40%)",
                "text-halo-color": "rgba(255, 255, 255, 0.8)",
                "text-halo-width": 1.5,
            ],
        ]
    }

    // MARK: - Raster Style

    /// Creates a complete raster tile style with optional contour layers.
    ///
    /// - Parameters:
    ///   - tileURL: The URL template for raster tiles.
    ///   - name: The style name (default: "RasterStyle").
    ///   - includeContours: Whether to include contour source and layers (default: true).
    ///   - contourProvider: Optional contour provider used when contours are included.
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildRasterStyle(
        tileURL: String,
        name: String = "RasterStyle",
        includeContours: Bool = true,
        contourProvider: ContourTileProviding? = nil
    ) throws -> Data {
        var sources: [String: Any] = [
            SourceID.rasterTiles.identifier: [
                "type": "raster",
                "tiles": [tileURL],
                "tileSize": 256,
                "minzoom": 0,
                "maxzoom": 17,
            ],
        ]

        var layers: [[String: Any]] = [
            [
                "id": "raster-layer",
                "type": "raster",
                "source": SourceID.rasterTiles.identifier,
                "minzoom": 0,
                "maxzoom": 22,
            ],
        ]

        if includeContours, let contourProvider {
            sources[SourceID.contours.identifier] = contourSourceJSON(using: contourProvider)
            layers.append(contentsOf: contourLayersJSON(using: contourProvider))
        }

        let style: [String: Any] = [
            "version": 8,
            "name": name,
            "sources": sources,
            "layers": layers,
        ]

        return try JSONSerialization.data(
            withJSONObject: style,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    // MARK: - Contour-Only Style

    /// Creates a minimal style containing only contour source and layers.
    ///
    /// Used for downloading contour tiles as a separate offline pack.
    ///
    /// - Parameter provider: The contour tile provider configuration.
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildContourOnlyStyle(using provider: ContourTileProviding) throws -> Data {
        let style: [String: Any] = [
            "version": 8,
            "name": "ContourStyle",
            "sources": [
                SourceID.contours.identifier: contourSourceJSON(using: provider),
            ],
            "layers": contourLayersJSON(using: provider),
        ]

        return try JSONSerialization.data(
            withJSONObject: style,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    /// Creates a minimal style JSON string containing only contour source and layers.
    ///
    /// This is a convenience wrapper that returns a String instead of Data.
    ///
    /// - Parameter provider: The contour tile provider configuration.
    /// - Returns: The style JSON as a String, or nil if serialization fails.
    static func buildContourOnlyStyleString(using provider: ContourTileProviding) -> String? {
        guard let data = try? buildContourOnlyStyle(using: provider),
              let string = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return string
    }

    // MARK: - Vector Style Merging

    /// Adds contour source and optionally layers to an existing style JSON.
    ///
    /// Used for vector styles where we fetch the base style from a remote URL
    /// and then merge in our contour overlays.
    ///
    /// - Parameters:
    ///   - baseStyleData: The base style JSON as Data.
    ///   - contourProvider: The contour tile provider.
    ///   - includeLayers: Whether to include contour layers (true for download, config-based for render).
    /// - Returns: The merged style JSON as Data.
    /// - Throws: If JSON parsing or serialization fails.
    static func addContoursToStyle(
        baseStyleData: Data,
        contourProvider: ContourTileProviding,
        includeLayers: Bool
    ) throws -> Data {
        guard var styleDict = try JSONSerialization.jsonObject(with: baseStyleData) as? [String: Any] else {
            throw StyleResolutionError.styleGenerationFailed(reason: "Invalid base style JSON")
        }

        // Add contour source
        var sources = styleDict["sources"] as? [String: Any] ?? [:]
        sources[SourceID.contours.identifier] = contourSourceJSON(using: contourProvider)
        styleDict["sources"] = sources

        // Add contour layers if requested
        if includeLayers {
            var layers = styleDict["layers"] as? [[String: Any]] ?? []
            layers.append(contentsOf: contourLayersJSON(using: contourProvider))
            styleDict["layers"] = layers
        }

        return try JSONSerialization.data(
            withJSONObject: styleDict,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    // MARK: - Download Style (All Sources)

    /// Creates a complete style with ALL sources and layers for downloading.
    ///
    /// This style is used for offline downloads to ensure all tile types are cached.
    /// The configuration doesn't affect this style - all layers are included.
    ///
    /// - Parameters:
    ///   - style: The map style (determines base layer type).
    ///   - tileURL: The raster tile URL template (for terrain style).
    ///   - contourProvider: The contour tile provider.
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildDownloadStyle(
        for style: MapStyle,
        tileURL: String,
        contourProvider: ContourTileProviding
    ) throws -> Data {
        let overlays = OverlayRegistry.jsonOverlays(contourProvider: contourProvider)

        return try buildStyle(
            base: .raster(tileURL: tileURL, name: "\(style.rawValue)_download"),
            overlays: overlays,
            configuration: MapLayerConfiguration(),  // Ignored due to includeAllForDownload
            includeAllForDownload: true
        )
    }

    // MARK: - Render Style (Configurable Layers)

    /// Creates a style with configurable layer visibility for rendering.
    ///
    /// Sources are always included (for cache hits), but layers are filtered
    /// based on the configuration.
    ///
    /// - Parameters:
    ///   - style: The map style.
    ///   - tileURL: The raster tile URL template.
    ///   - configuration: The layer visibility configuration.
    ///   - contourProvider: The contour tile provider.
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildRenderStyle(
        for style: MapStyle,
        tileURL: String,
        configuration: MapLayerConfiguration,
        contourProvider: ContourTileProviding
    ) throws -> Data {
        var sources: [String: Any] = [
            SourceID.rasterTiles.identifier: [
                "type": "raster",
                "tiles": [tileURL],
                "tileSize": 256,
                "minzoom": 0,
                "maxzoom": 17,
            ],
            // Always include contour source for cache hits
            SourceID.contours.identifier: contourSourceJSON(using: contourProvider),
        ]

        var layers: [[String: Any]] = [
            [
                "id": "raster-layer",
                "type": "raster",
                "source": SourceID.rasterTiles.identifier,
                "minzoom": 0,
                "maxzoom": 22,
            ],
        ]

        // Only add contour layers if enabled
        if configuration.contoursEnabled {
            layers.append(contentsOf: contourLayersJSON(using: contourProvider))
        }

        let styleDict: [String: Any] = [
            "version": 8,
            "name": "\(style.rawValue)_render",
            "sources": sources,
            "layers": layers,
        ]

        return try JSONSerialization.data(
            withJSONObject: styleDict,
            options: [.prettyPrinted, .sortedKeys]
        )
    }
}
