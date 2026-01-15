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
    private static func createOfflineStyle() throws -> URL {
        // Ensure cache directory exists
        try FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true
        )

        // Load bundled style JSON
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

        // Write modified style to cache (versioned to invalidate old styles)
        let modifiedStyleURL = cacheDirectory.appendingPathComponent("offline-style-v2.json")
        let modifiedData = try JSONSerialization.data(
            withJSONObject: styleJSON,
            options: [.prettyPrinted, .sortedKeys]
        )
        try modifiedData.write(to: modifiedStyleURL)

        return modifiedStyleURL
    }

    /// Modifies the style JSON for hybrid offline/online operation.
    /// Creates two sources: bundled MBTiles (zoom 0-6) and online URL (zoom 7+).
    /// MLNOfflineStorage will serve cached tiles for the online source when available.
    private static func modifySourcesForOffline(_ style: [String: Any]) -> [String: Any] {
        var modifiedStyle = style

        guard var sources = style["sources"] as? [String: Any],
              var layers = style["layers"] as? [[String: Any]]
        else {
            return modifiedStyle
        }

        // 1. Create hybrid sources: bundled MBTiles (zoom 0-6) + online (zoom 7+)
        if var vectorSource = sources[vectorSourceID] as? [String: Any] {
            // Create base source pointing to bundled MBTiles (zoom 0-6)
            var baseSource = vectorSource
            if let mbtilesPath = Bundle.main.path(
                forResource: baseTilesMBTilesName,
                ofType: "mbtiles"
            ) {
                baseSource["url"] = "mbtiles://\(mbtilesPath)"
                baseSource["maxzoom"] = 6
                sources["\(vectorSourceID)-base"] = baseSource
                print("OfflineStyleLoader: Created base source from bundled MBTiles (zoom 0-6)")
            }

            // Keep online source for zoom 7+ (MLNOfflineStorage serves cached tiles)
            vectorSource["minzoom"] = 7
            sources[vectorSourceID] = vectorSource
            print("OfflineStyleLoader: Configured online source for zoom 7+ (cached tiles)")
        }

        // 2. Duplicate layers for hybrid zoom handling
        var newLayers: [[String: Any]] = []
        for var layer in layers {
            if let source = layer["source"] as? String, source == vectorSourceID {
                // Create base layer (zoom 0-6) pointing to bundled MBTiles
                var baseLayer = layer
                let layerID = layer["id"] as? String ?? "unknown"
                baseLayer["id"] = "\(layerID)-base"
                baseLayer["source"] = "\(vectorSourceID)-base"

                // Merge zoom constraints: don't exceed zoom 6 for base layer
                let existingMaxZoom = layer["maxzoom"] as? Int ?? Int.max
                baseLayer["maxzoom"] = min(6, existingMaxZoom)
                newLayers.append(baseLayer)

                // Original layer becomes online layer (zoom 7+)
                let existingMinZoom = layer["minzoom"] as? Int ?? 0
                layer["minzoom"] = max(7, existingMinZoom)
                // Keep existing maxzoom if present
            }
            newLayers.append(layer)
        }

        modifiedStyle["sources"] = sources
        modifiedStyle["layers"] = newLayers

        print("OfflineStyleLoader: Created \(newLayers.count) layers (hybrid base + online)")
        return modifiedStyle
    }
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
