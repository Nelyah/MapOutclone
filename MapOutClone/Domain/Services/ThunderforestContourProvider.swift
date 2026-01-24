import Foundation

/// Contour tile provider using Thunderforest's Outdoors v2 tileset.
///
/// Uses URL parameter authentication (Thunderforest Vector API standard).
/// Reference: https://www.thunderforest.com/docs/thunderforest.outdoors-v2/
///
/// **Free tier:** 150,000 requests/month without credit card.
struct ThunderforestContourProvider: ContourTileProviding {
    /// TileJSON URL for proper MapLibre tile loading.
    var tileJSONURL: String {
        let key = Secrets.thunderforestAPIKey
        return "https://tile.thunderforest.com/thunderforest.outdoors-v2.json?apikey=\(key)"
    }

    /// Tile URL template for MapLibre rendering.
    var tileURLTemplate: String {
        let key = Secrets.thunderforestAPIKey
        return "https://tile.thunderforest.com/thunderforest.outdoors-v2/{z}/{x}/{y}.pbf?apikey=\(key)"
    }

    /// Thunderforest uses "elevation" as the source layer name for contours.
    var sourceLayerIdentifier: String {
        "elevation"
    }

    /// Property name containing elevation value in meters.
    var elevationProperty: String {
        "height"
    }

    /// Minimum zoom level for contour data.
    var minZoom: Int {
        9
    }

    /// Maximum zoom level for contour data.
    var maxZoom: Int {
        14
    }

    /// Authentication host for MLNOfflineStorage URL filtering.
    var authHost: String? {
        "tile.thunderforest.com"
    }

    /// Returns nil as Thunderforest uses URL-based authentication only.
    func authorizationHeader() -> String? {
        nil // URL-based auth only
    }
}
