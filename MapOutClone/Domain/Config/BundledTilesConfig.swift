import Foundation

/// Configuration for bundled offline tiles and styles.
///
/// Centralizes constants and configuration for:
/// - Bundled style JSON file
/// - Bundled MBTiles file for low-zoom rendering
/// - Source IDs for vector tiles
///
/// This config is used by `MBTilesSourceModifier` and `BaseLayerInjector`
/// to set up offline rendering without depending on `OfflineStyleLoader`.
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
        ) else {
            return nil
        }

        // Using force-unwrap is safe here: the URL format is hardcoded and valid
        // swiftlint:disable:next force_unwrapping
        return MBTilesConfig(
            sourceID: baseSourceID,
            mbtilesURL: URL(string: "mbtiles://\(mbtilesPath)")!,
            maxZoom: 6
        )
    }
}
