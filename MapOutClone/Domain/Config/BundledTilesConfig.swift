import CryptoKit
import Foundation

/// Configuration for bundled offline tiles and styles.
///
/// Centralizes constants and configuration for:
/// - Bundled style JSON file
/// - Bundled MBTiles file for low-zoom rendering
/// - Source IDs for vector tiles
///
/// This config is used by `MBTilesSourceModifier` and `BaseLayerInjector`
/// to set up offline rendering.
enum BundledTilesConfig {
    // MARK: - Constants

    /// Name of the bundled style JSON file (without extension).
    static let bundledStyleName = "liberty-style"

    /// Name of the bundled base tiles MBTiles file (without extension).
    static let baseTilesMBTilesName = "world-base"

    /// Identifier for the main vector tile source in the style JSON.
    static let vectorSourceID = "openmaptiles"

    /// Identifier for the base tile source (bundled MBTiles, zoom 0-6).
    static let baseSourceID = "openmaptiles-base"

    // MARK: - MBTiles Configuration

    /// Configuration for the bundled MBTiles source.
    /// Used by MapView to add the source programmatically after style loads.
    struct MBTilesConfig {
        /// The source identifier for MapLibre.
        let sourceID: String
        /// URL with mbtiles:// scheme pointing to the bundle file.
        let mbtilesURL: URL
        /// Maximum zoom level available in the MBTiles.
        let maxZoom: Int
    }

    /// Returns true if the base tiles MBTiles file is bundled with the app.
    static var hasBaseTiles: Bool {
        Bundle.main.path(forResource: baseTilesMBTilesName, ofType: "mbtiles") != nil
    }

    /// Returns the configuration for the bundled MBTiles, if available.
    /// MapView uses this to add the mbtiles source programmatically after style loads.
    static var mbtilesConfig: MBTilesConfig? {
        guard let mbtilesPath = Bundle.main.path(
            forResource: baseTilesMBTilesName,
            ofType: "mbtiles"
        ),
            let url = URL(string: "mbtiles://\(mbtilesPath)")
        else {
            return nil
        }

        return MBTilesConfig(
            sourceID: baseSourceID,
            mbtilesURL: url,
            maxZoom: 6
        )
    }

    /// Returns the source JSON for the bundled MBTiles, if available.
    ///
    /// This can be embedded directly in the style JSON so the source is available
    /// when the style loads, rather than being added programmatically after.
    ///
    /// Uses `"tiles"` array format instead of `"url"` because MapLibre iOS
    /// silently fails to render local mbtiles with the `"url"` format.
    /// See: https://github.com/maplibre/maplibre-native/issues/1366
    static var baseSourceJSON: [String: Any]? {
        guard let config = mbtilesConfig else { return nil }
        return [
            "type": "vector",
            "tiles": [config.mbtilesURL.absoluteString],
            "maxzoom": config.maxZoom,
        ]
    }

    /// Short hash of the bundle path for cache invalidation.
    ///
    /// When the app is reinstalled, it gets a new bundle UUID, which changes
    /// the mbtiles:// URL embedded in cached styles. This hash ensures the
    /// cache is invalidated when the bundle path changes.
    static var bundlePathHash: String {
        guard let path = Bundle.main.path(forResource: baseTilesMBTilesName, ofType: "mbtiles") else {
            return "none"
        }
        return stableHashPrefix(for: path)
    }

    /// Returns a deterministic short hash prefix for a given input string.
    ///
    /// Uses SHA-256 to avoid process-randomized hashing (`hashValue`), which
    /// changes across launches and would invalidate style cache keys unnecessarily.
    ///
    /// - Parameters:
    ///   - value: Input string to hash.
    ///   - length: Number of hex characters to return.
    /// - Returns: Lowercase hex prefix with at most `length` characters.
    static func stableHashPrefix(for value: String, length: Int = 8) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return String(hex.prefix(max(0, length)))
    }
}
