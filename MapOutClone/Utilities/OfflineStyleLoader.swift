import Foundation

/// Loads and configures map styles for offline-only operation.
/// Modifies bundled style JSON to reference local MBTiles and cached resources.
enum OfflineStyleLoader {
    // MARK: - Constants

    /// Name of the bundled style JSON file (without extension).
    private static let bundledStyleName = "liberty-style"

    /// Name of the bundled base tiles MBTiles file (without extension).
    private static let baseTilesMBTilesName = "world-base"

    /// Identifier for the vector tile source in the style JSON.
    private static let vectorSourceID = "openmaptiles"

    /// Cache directory for modified style files.
    private static var cacheDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OfflineStyles", isDirectory: true)
    }

    // MARK: - Public API

    /// Returns URL to the offline-ready style JSON.
    /// The style is modified to reference local MBTiles for vector tiles.
    /// - Returns: File URL to the modified style JSON, or nil if setup fails.
    static func offlineStyleURL() -> URL? {
        do {
            return try createOfflineStyle()
        } catch {
            print("OfflineStyleLoader: Failed to create offline style: \(error)")
            return nil
        }
    }

    /// Checks if the base tiles MBTiles file is bundled with the app.
    /// - Returns: True if the MBTiles file exists in the app bundle.
    static var hasBaseTiles: Bool {
        Bundle.main.path(forResource: baseTilesMBTilesName, ofType: "mbtiles") != nil
    }

    // MARK: - Private Implementation

    /// Creates the offline style by modifying the bundled style JSON.
    /// The style file is cached and only regenerated if missing or invalid.
    /// This is critical for MLNOfflineStorage cache matching - the same file must be used
    /// for both download and display to ensure cache keys match.
    private static func createOfflineStyle() throws -> URL {
        // Ensure cache directory exists
        try FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true
        )

        // v6: Contour layers in style JSON (not programmatic) for reliable rendering
        let modifiedStyleURL = cacheDirectory.appendingPathComponent("offline-style-v6.json")

        // Return existing file if valid - don't regenerate!
        // Regenerating changes file timestamp which breaks MLNOfflineStorage cache key matching.
        if FileManager.default.fileExists(atPath: modifiedStyleURL.path) {
            if let data = try? Data(contentsOf: modifiedStyleURL),
               let _ = try? JSONSerialization.jsonObject(with: data)
            {
                print("OfflineStyleLoader: Using existing cached style file")
                return modifiedStyleURL
            }
            print("OfflineStyleLoader: Existing style file invalid, regenerating")
        }

        // Only create new file if doesn't exist or is invalid
        guard let bundledStyleURL = Bundle.main.url(
            forResource: bundledStyleName,
            withExtension: "json"
        ) else {
            throw OfflineStyleError.bundledStyleNotFound
        }

        let styleData = try Data(contentsOf: bundledStyleURL)
        guard var styleJSON = try JSONSerialization.jsonObject(
            with: styleData
        ) as? [String: Any] else {
            throw OfflineStyleError.invalidStyleJSON
        }

        // Modify sources to use local MBTiles
        styleJSON = modifySourcesForOffline(styleJSON)

        // Write modified style to cache
        let modifiedData = try JSONSerialization.data(
            withJSONObject: styleJSON,
            options: [.prettyPrinted, .sortedKeys]
        )
        try modifiedData.write(to: modifiedStyleURL)
        print("OfflineStyleLoader: Created new offline style file")

        return modifiedStyleURL
    }

    /// Modifies the style JSON for offline operation.
    /// Creates base layers for zoom 0-6 that reference a source added programmatically after style loads.
    /// The mbtiles source is NOT included here to avoid download failures (mbtiles:// URLs can't be fetched).
    private static func modifySourcesForOffline(_ style: [String: Any]) -> [String: Any] {
        var modifiedStyle = style

        guard var sources = style["sources"] as? [String: Any],
              let layers = style["layers"] as? [[String: Any]]
        else {
            return modifiedStyle
        }

        // Configure online source for zoom 7+ (MLNOfflineStorage serves cached tiles)
        if var vectorSource = sources[vectorSourceID] as? [String: Any] {
            vectorSource["minzoom"] = 7
            sources[vectorSourceID] = vectorSource
            print("OfflineStyleLoader: Configured online source for zoom 7+ (cached tiles)")
        }

        // Create base layers for zoom 0-6 that reference mbtiles source (added after style loads)
        // These layers preserve the original predicates/filters from the style JSON
        var newLayers: [[String: Any]] = []
        for var layer in layers {
            if let source = layer["source"] as? String, source == vectorSourceID {
                // Create base layer (zoom 0-6) pointing to mbtiles source (added later)
                var baseLayer = layer
                let layerID = layer["id"] as? String ?? "unknown"
                baseLayer["id"] = "\(layerID)-base"
                baseLayer["source"] = "\(vectorSourceID)-base"

                // Set zoom constraints: only zoom 0-6 for base layer
                let existingMaxZoom = layer["maxzoom"] as? Int ?? Int.max
                baseLayer["maxzoom"] = min(6, existingMaxZoom)
                newLayers.append(baseLayer)

                // Original layer becomes online layer (zoom 7+)
                let existingMinZoom = layer["minzoom"] as? Int ?? 0
                layer["minzoom"] = max(7, existingMinZoom)
            }
            newLayers.append(layer)
        }

        // Add contour source for offline contour tiles
        let contourProvider = MapTilerContourProvider()
        sources["contours"] = [
            "type": "vector",
            "tiles": [contourProvider.tileURLTemplate],
            "minzoom": contourProvider.minZoom,
            "maxzoom": contourProvider.maxZoom,
        ]
        print("OfflineStyleLoader: Added contour source (zoom \(contourProvider.minZoom)-\(contourProvider.maxZoom))")

        // Add contour layers to style JSON (not programmatically)
        // This ensures source and layers are both in JSON, which MapLibre handles reliably.
        let contourLayers: [[String: Any]] = [
            [
                "id": "contour-lines-minor",
                "type": "line",
                "source": "contours",
                "source-layer": contourProvider.sourceLayerIdentifier,
                "minzoom": contourProvider.minZoom,
                "paint": [
                    "line-color": "rgba(139, 90, 43, 0.6)",
                    "line-width": 1.0,
                ],
            ],
            [
                "id": "contour-lines-major",
                "type": "line",
                "source": "contours",
                "source-layer": contourProvider.sourceLayerIdentifier,
                "minzoom": contourProvider.minZoom,
                "filter": ["==", ["%", ["get", contourProvider.elevationProperty], 50], 0],
                "paint": [
                    "line-color": "rgba(139, 90, 43, 0.8)",
                    "line-width": 2.0,
                ],
            ],
            [
                "id": "contour-labels",
                "type": "symbol",
                "source": "contours",
                "source-layer": contourProvider.sourceLayerIdentifier,
                "minzoom": contourProvider.minZoom + 2,
                "filter": ["==", ["%", ["get", contourProvider.elevationProperty], 50], 0],
                "layout": [
                    "symbol-placement": "line",
                    "text-field": ["concat", ["to-string", ["get", contourProvider.elevationProperty]], "m"],
                    "text-size": 10,
                    "text-max-angle": 25,
                ],
                "paint": [
                    "text-color": "rgba(139, 90, 43, 1)",
                    "text-halo-color": "rgba(255, 255, 255, 0.8)",
                    "text-halo-width": 1.5,
                ],
            ],
        ]
        newLayers.append(contentsOf: contourLayers)
        print("OfflineStyleLoader: Added \(contourLayers.count) contour layers to style JSON")

        modifiedStyle["sources"] = sources
        modifiedStyle["layers"] = newLayers

        print("OfflineStyleLoader: Created \(newLayers.count) layers (base + online + contours)")
        return modifiedStyle
    }

    // MARK: - MBTiles Configuration

    /// Configuration for the bundled MBTiles source.
    /// Used by MapView to add the source programmatically after style loads.
    struct MBTilesConfig {
        let sourceID: String
        let mbtilesURL: URL
        let maxZoom: Int
    }

    /// Returns the configuration for the bundled MBTiles, if available.
    /// MapView uses this to add the mbtiles source programmatically after style loads.
    static var mbtilesConfig: MBTilesConfig? {
        guard let mbtilesPath = Bundle.main.path(
            forResource: baseTilesMBTilesName,
            ofType: "mbtiles"
        ) else {
            return nil
        }
        return MBTilesConfig(
            sourceID: "\(vectorSourceID)-base",
            mbtilesURL: URL(string: "mbtiles://\(mbtilesPath)")!,
            maxZoom: 6
        )
    }

    /// The source ID for the main vector tiles (used for duplicating layers).
    static var mainVectorSourceID: String { vectorSourceID }
}

// MARK: - Errors

/// Errors that can occur during offline style loading.
enum OfflineStyleError: Error, LocalizedError {
    /// The bundled style JSON file was not found.
    case bundledStyleNotFound
    /// The style JSON could not be parsed.
    case invalidStyleJSON
    /// The MBTiles file was not found.
    case mbtilesNotFound

    var errorDescription: String? {
        switch self {
        case .bundledStyleNotFound:
            "Bundled style JSON not found in app bundle"
        case .invalidStyleJSON:
            "Style JSON could not be parsed"
        case .mbtilesNotFound:
            "MBTiles file not found in app bundle"
        }
    }
}
