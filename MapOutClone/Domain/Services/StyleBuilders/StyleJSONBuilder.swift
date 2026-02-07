import Foundation

/// Centralizes all MapLibre style JSON generation.
///
/// Provides consistent JSON structures for sources and layers across the app.
/// Uses type-safe `LayerID` and `SourceID` constants for identifier consistency.
enum StyleJSONBuilder {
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
            let contourOverlay = ContourOverlay(provider: contourProvider)
            if let sourceJSON = contourOverlay.sourceJSON() {
                sources[SourceID.contours.identifier] = sourceJSON
            }
            layers.append(contentsOf: contourOverlay.layersJSON())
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
        let contourOverlay = ContourOverlay(provider: provider)
        var sources: [String: Any] = [:]
        if let sourceJSON = contourOverlay.sourceJSON() {
            sources[SourceID.contours.identifier] = sourceJSON
        }

        let style: [String: Any] = [
            "version": 8,
            "name": "ContourStyle",
            "sources": sources,
            "layers": contourOverlay.layersJSON(),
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
    ///   - configuration: Layer visibility configuration controlling which overlays are included.
    ///   - includeAllForDownload: When true, ignores configuration and includes all layers.
    /// - Returns: The merged style JSON as Data.
    /// - Throws: If JSON parsing or serialization fails.
    static func addContoursToStyle(
        baseStyleData: Data,
        contourProvider: ContourTileProviding,
        configuration: MapLayerConfiguration,
        includeAllForDownload: Bool = false
    ) throws -> Data {
        var overlays = OverlayRegistry.jsonOverlays(
            contourProvider: contourProvider,
            configuration: configuration
        )
        if includeAllForDownload {
            // Download styles must include DEM source/layer so hillshade tiles are
            // fetched into offline storage for later runtime rendering.
            overlays.append(HillshadeDownloadOverlay())
        }

        return try buildStyle(
            base: .vector(baseStyleData: baseStyleData),
            overlays: overlays,
            configuration: configuration,
            includeAllForDownload: includeAllForDownload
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
        var overlays = OverlayRegistry.jsonOverlays(contourProvider: contourProvider)
        overlays.append(HillshadeDownloadOverlay())

        return try buildStyle(
            base: .raster(tileURL: tileURL, name: "\(style.rawValue)_download"),
            overlays: overlays,
            configuration: MapLayerConfiguration(), // Ignored due to includeAllForDownload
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
        let overlays = OverlayRegistry.jsonOverlays(
            contourProvider: contourProvider,
            configuration: configuration
        )

        return try buildStyle(
            base: .raster(tileURL: tileURL, name: "\(style.rawValue)_render"),
            overlays: overlays,
            configuration: configuration,
            includeAllForDownload: false
        )
    }
}

/// Download-only hillshade overlay that contributes raster DEM source JSON.
///
/// This overlay is used only in download styles so MLNOfflineStorage fetches
/// DEM tiles deterministically during pack creation. Runtime rendering still
/// uses `HillshadeOverlay` for programmatic source/layer application.
private struct HillshadeDownloadOverlay: StyleOverlay {
    /// Unique identifier for this download overlay.
    var overlayID: String { "hillshade-download" }

    /// Source identifier matching runtime hillshade source ID.
    var sourceID: SourceID { .terrainDEM }

    /// Layer identifier matching runtime hillshade layer ID.
    var layerIDs: [LayerID] { [.hillshade] }

    /// Download JSON source does not require programmatic creation.
    var requiresProgrammaticSource: Bool { false }

    /// Returns raster DEM source JSON for download-time caching.
    ///
    /// - Returns: MapLibre JSON source definition using Terrarium DEM tiles.
    func sourceJSON() -> [String: Any]? {
        [
            "type": "raster-dem",
            "tiles": [HillshadeOverlay.tileURLTemplate],
            "tileSize": 256,
            "maxzoom": 14,
            "encoding": "terrarium",
        ]
    }

    /// Returns a hillshade layer referencing the DEM source for download styles.
    ///
    /// - Returns: Single hillshade layer JSON entry.
    func layersJSON() -> [[String: Any]] {
        [
            [
                "id": LayerID.hillshade.identifier,
                "type": "hillshade",
                "source": SourceID.terrainDEM.identifier,
            ],
        ]
    }
}
