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
        offlineStyleURL(contourProvider: nil, includeContours: true)
    }

    /// Returns URL to the offline-ready style JSON with optional contour support.
    /// - Parameters:
    ///   - contourProvider: Optional contour tile provider for contour layers.
    ///   - includeContours: Whether contour layers should be included.
    /// - Returns: File URL to the modified style JSON, or nil if setup fails.
    static func offlineStyleURL(
        contourProvider: ContourTileProviding?,
        includeContours: Bool
    ) -> URL? {
        do {
            return try createOfflineStyle(
                contourProvider: contourProvider,
                includeContours: includeContours
            )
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

    /// Returns the explicit availability status of the cached offline style file.
    static func offlineStyleStatus() -> OfflineStyleStatus {
        let expectedURL = offlineStyleFileURL()
        if !FileManager.default.fileExists(atPath: expectedURL.path) {
            return .missing(expectedURL)
        }

        do {
            let data = try Data(contentsOf: expectedURL)
            guard let styleJSON = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return .invalid(expectedURL, OfflineStyleError.invalidStyleJSON)
            }
            if hasUnresolvedTileJSON(in: styleJSON) {
                return .invalid(expectedURL, OfflineStyleError.tileJSONNotResolved)
            }
            return .available(expectedURL)
        } catch {
            return .invalid(expectedURL, error)
        }
    }

    /// Regenerates the offline style file and returns the new URL.
    static func regenerateOfflineStyle() throws -> URL {
        try regenerateOfflineStyle(contourProvider: nil, includeContours: true)
    }

    /// Regenerates the offline style file and returns the new URL.
    /// - Parameters:
    ///   - contourProvider: Optional contour tile provider for contour layers.
    ///   - includeContours: Whether contour layers should be included.
    /// - Returns: The regenerated offline style URL.
    static func regenerateOfflineStyle(
        contourProvider: ContourTileProviding?,
        includeContours: Bool
    ) throws -> URL {
        try createOfflineStyle(
            forceRegenerate: true,
            contourProvider: contourProvider,
            includeContours: includeContours
        )
    }

    // MARK: - Private Implementation

    /// Creates the offline style by modifying the bundled style JSON.
    /// The style file is cached and only regenerated if missing or invalid.
    /// This is critical for MLNOfflineStorage cache matching - the same file must be used
    /// for both download and display to ensure cache keys match.
    private static func createOfflineStyle(
        forceRegenerate: Bool = false,
        contourProvider: ContourTileProviding?,
        includeContours: Bool
    ) throws -> URL {
        // Ensure cache directory exists
        try FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true
        )

        // v12: Fix layer ID verification, force regeneration
        let modifiedStyleURL = offlineStyleFileURL()

        // Return existing file if valid - don't regenerate!
        // Regenerating changes file timestamp which breaks MLNOfflineStorage cache key matching.
        if !forceRegenerate, FileManager.default.fileExists(atPath: modifiedStyleURL.path) {
            if let data = try? Data(contentsOf: modifiedStyleURL),
               (try? JSONSerialization.jsonObject(with: data)) != nil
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
        styleJSON = try modifySourcesForOffline(
            styleJSON,
            contourProvider: contourProvider,
            includeContours: includeContours
        )

        // Write modified style to cache
        let modifiedData = try JSONSerialization.data(
            withJSONObject: styleJSON,
            options: [.prettyPrinted, .sortedKeys]
        )
        try modifiedData.write(to: modifiedStyleURL)
        print("OfflineStyleLoader: Created new offline style file")

        return modifiedStyleURL
    }

    /// Returns the expected file URL for the cached offline style.
    private static func offlineStyleFileURL() -> URL {
        cacheDirectory.appendingPathComponent("offline-style-v12.json")
    }

    /// Modifies the style JSON for offline operation.
    /// Creates base layers for zoom 0-6 that reference a source added programmatically after style loads.
    /// The mbtiles source is NOT included here to avoid download failures (mbtiles:// URLs can't be fetched).
    private static func modifySourcesForOffline(
        _ style: [String: Any],
        contourProvider: ContourTileProviding?,
        includeContours: Bool
    ) throws -> [String: Any] {
        var modifiedStyle = style

        guard var sources = style["sources"] as? [String: Any],
              let layers = style["layers"] as? [[String: Any]]
        else {
            return modifiedStyle
        }

        // Configure online source for zoom 7+ (MLNOfflineStorage serves cached tiles)
        if var vectorSource = sources[vectorSourceID] as? [String: Any] {
            try resolveTileJSONIfNeeded(&vectorSource)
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

        if includeContours, let contourProvider {
            // Add contour source and layers via StyleJSONBuilder for consistency
            sources[SourceID.contours.identifier] = StyleJSONBuilder.contourSourceJSON(using: contourProvider)
            let contourZoomRange = "\(contourProvider.minZoom)-\(contourProvider.maxZoom)"
            print("OfflineStyleLoader: Added contour source (zoom \(contourZoomRange))")

            let contourLayers = StyleJSONBuilder.contourLayersJSON(using: contourProvider)
            newLayers.append(contentsOf: contourLayers)
            print("OfflineStyleLoader: Added \(contourLayers.count) contour layers to style JSON")
        }

        modifiedStyle["sources"] = sources
        modifiedStyle["layers"] = newLayers

        print("OfflineStyleLoader: Created \(newLayers.count) layers (base + online + contours)")
        return modifiedStyle
    }

    /// Returns true if the style JSON still contains a tileJSON URL for the main vector source.
    private static func hasUnresolvedTileJSON(in styleJSON: [String: Any]) -> Bool {
        guard let sources = styleJSON["sources"] as? [String: Any],
              let vectorSource = sources[vectorSourceID] as? [String: Any]
        else {
            return false
        }
        return vectorSource["url"] != nil
    }

    /// Resolves tileJSON URLs to explicit tile URL templates for offline stability.
    private static func resolveTileJSONIfNeeded(_ vectorSource: inout [String: Any]) throws {
        guard vectorSource["tiles"] == nil,
              let urlString = vectorSource["url"] as? String,
              let tileJSONURL = URL(string: urlString)
        else {
            return
        }

        do {
            let tiles = try resolveTileURLs(from: tileJSONURL)
            vectorSource["tiles"] = tiles
            vectorSource.removeValue(forKey: "url")
            print("OfflineStyleLoader: Resolved tileJSON to fixed tile URLs")
        } catch {
            print("OfflineStyleLoader: Failed to resolve tileJSON: \(error)")
            throw OfflineStyleError.tileJSONResolutionFailed
        }
    }

    /// Loads a TileJSON document and returns its tile URL templates.
    static func resolveTileURLs(from tileJSONURL: URL) throws -> [String] {
        let data = try Data(contentsOf: tileJSONURL)
        return try parseTileURLs(from: data)
    }

    /// Parses a TileJSON payload and returns its tile URL templates.
    static func parseTileURLs(from data: Data) throws -> [String] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tiles = json["tiles"] as? [String],
              !tiles.isEmpty
        else {
            throw OfflineStyleError.tileJSONMissingTiles
        }
        return tiles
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
    /// The cached style file still references a tileJSON URL.
    case tileJSONNotResolved
    /// The tileJSON URL could not be resolved into tile templates.
    case tileJSONResolutionFailed
    /// The tileJSON payload did not contain tile templates.
    case tileJSONMissingTiles

    var errorDescription: String? {
        switch self {
        case .bundledStyleNotFound:
            "Bundled style JSON not found in app bundle"
        case .invalidStyleJSON:
            "Style JSON could not be parsed"
        case .mbtilesNotFound:
            "MBTiles file not found in app bundle"
        case .tileJSONNotResolved:
            "Offline style still references a tileJSON URL"
        case .tileJSONResolutionFailed:
            "TileJSON URL could not be resolved into tile templates"
        case .tileJSONMissingTiles:
            "TileJSON payload did not include tile templates"
        }
    }
}
