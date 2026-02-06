import Foundation

/// Classifies URLs for network blocking decisions.
///
/// Extracts URL classification logic from OfflineNetworkBlocker
/// for testability and reuse.
enum ContourURLClassifier {
    /// URL classification result.
    enum Classification: Equatable {
        /// TileJSON metadata URL - should always be allowed (needed for source discovery)
        case tileJSON
        /// Contour tile URL (.pbf containing "contours") - subject to blocking
        case contourTile
        /// Regular tile URL (.pbf, /planet/, etc.) - subject to blocking
        case regularTile
        /// Resource URL (styles, fonts, sprites, glyphs) - always allowed
        case resource
        /// Other URL - allowed by default
        case other
    }

    /// Classifies a URL for network blocking decisions.
    ///
    /// - Parameter urlString: The URL to classify.
    /// - Returns: The classification determining how the URL should be handled.
    static func classify(_ urlString: String) -> Classification {
        // Resources are always allowed
        if urlString.contains("/styles/") ||
            urlString.contains("/sprites/") ||
            urlString.contains("/fonts/") ||
            urlString.contains("/glyphs/")
        {
            return .resource
        }

        // TileJSON is metadata, not a tile - must be allowed for source discovery
        if urlString.contains("tiles.json") {
            return .tileJSON
        }

        // Check if it's a contour-related URL
        let isContourRelated = urlString.contains("contours") || urlString.contains("contour")

        // Check if it's an actual tile request (vector .pbf, base map /planet/, or raster .png tiles)
        let isTileRequest = urlString.contains(".pbf") ||
            urlString.contains("/planet/") ||
            urlString.hasSuffix(".png")

        if isContourRelated, isTileRequest {
            return .contourTile
        }

        if isTileRequest {
            return .regularTile
        }

        return .other
    }
}
