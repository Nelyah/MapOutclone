import Foundation

/// Centralizes all MapLibre style JSON generation.
///
/// Provides consistent JSON structures for sources and layers across the app.
/// Uses type-safe `LayerID` and `SourceID` constants for identifier consistency.
enum StyleJSONBuilder {
    // MARK: - Contour Source & Layers

    /// Creates the contour vector source JSON for inclusion in style definitions.
    ///
    /// Uses TileJSON URL to let MapLibre fetch proper tile metadata from MapTiler.
    /// TileJSON provides tile URLs, minzoom/maxzoom, bounds, and other configuration.
    ///
    /// MapLibre automatically handles overzooming when viewing at zoom levels beyond
    /// the tile source's native maxzoom (14 for MapTiler Contours v2).
    ///
    /// - Parameter provider: The contour tile provider configuration.
    /// - Returns: A dictionary representing the contour source.
    static func contourSourceJSON(using provider: ContourTileProviding) -> [String: Any] {
        // Use TileJSON URL for proper tile configuration from MapTiler.
        //
        // TileJSON provides:
        // - Correct tile URLs with authentication
        // - minzoom and maxzoom (tile availability)
        // - bounds and other metadata
        //
        // MapLibre should automatically overzoom at zoom levels beyond the tile maxzoom.
        // When viewing at zoom 15+, MapLibre uses zoom 14 tiles (the highest available).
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
            contourBaseLayer(using: provider),
            contourIndexLayer(using: provider),
            contourLabelLayer(using: provider),
        ]
    }

    /// Returns the contour layer for regular (non-index) contour lines.
    private static func contourBaseLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contour.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": contourRegularFilter(using: provider),
            "paint": [
                "line-color": "#8B5A2B",
                "line-opacity": 0.5,
                "line-width": 2.5,
            ],
        ]
    }

    /// Returns the contour layer for index contours (nth_line 10 or 5).
    private static func contourIndexLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contourIndex.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": contourIndexFilter(using: provider),
            "paint": [
                "line-color": "#4A2A0A",
                "line-opacity": 1.0,
                "line-width": 3.5,
            ],
        ]
    }

    /// Returns the symbol layer for contour labels on index contours.
    private static func contourLabelLayer(using provider: ContourTileProviding) -> [String: Any] {
        [
            "id": LayerID.contourLabel.identifier,
            "type": "symbol",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom + 1,
            "maxzoom": provider.maxZoom,
            "filter": contourIndexFilter(using: provider),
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

    /// Returns the filter for regular contours excluding index contours.
    private static func contourRegularFilter(using provider: ContourTileProviding) -> [Any] {
        [
            "all",
            [">", ["get", provider.elevationProperty], 0],
            ["!in", ["get", "nth_line"], ["literal", [10, 5]]],
        ]
    }

    /// Returns the filter for index contours and their labels.
    private static func contourIndexFilter(using provider: ContourTileProviding) -> [Any] {
        [
            "all",
            [">", ["get", provider.elevationProperty], 0],
            ["in", ["get", "nth_line"], ["literal", [10, 5]]],
        ]
    }

    // MARK: - Raster Style

    /// Creates a complete raster tile style with optional contour layers.
    ///
    /// - Parameters:
    ///   - tileURL: The URL template for raster tiles.
    ///   - name: The style name (default: "RasterStyle").
    ///   - includeContours: Whether to include contour source and layers (default: true).
    /// - Returns: The style JSON as Data.
    /// - Throws: If JSON serialization fails.
    static func buildRasterStyle(
        tileURL: String,
        name: String = "RasterStyle",
        includeContours: Bool = true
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

        if includeContours {
            let contourProvider = MapTilerContourProvider()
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
}
