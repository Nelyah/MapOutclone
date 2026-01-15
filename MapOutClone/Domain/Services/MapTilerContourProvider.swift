/// Contour tile provider using MapTiler's Contours v2 tileset.
/// Uses URL parameter authentication (MapTiler Tiles API doesn't support header auth).
/// Reference: https://docs.maptiler.com/schema/contours/
struct MapTilerContourProvider: ContourTileProviding {
    var tileURLTemplate: String {
        let key = Secrets.mapTilerAPIKey
        return "https://api.maptiler.com/tiles/contours-v2/{z}/{x}/{y}.pbf?key=\(key)"
    }

    var sourceLayerIdentifier: String {
        "contour"
    }

    var elevationProperty: String {
        "height"
    }

    var minZoom: Int {
        9
    }

    var maxZoom: Int {
        14
    }

    var authHost: String? {
        // MapTiler Tiles API uses URL parameter auth, not header auth
        "api.maptiler.com"
    }

    func authorizationHeader() -> String? {
        // MapTiler Tiles API doesn't support header auth
        nil
    }
}
