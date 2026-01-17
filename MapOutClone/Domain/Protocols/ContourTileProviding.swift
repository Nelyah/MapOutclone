/// Provides contour tile source configuration for map layers.
/// Implementations can use different tile providers (MapTiler, Thunderforest, etc.).
protocol ContourTileProviding {
    /// The TileJSON URL for the contour source.
    /// Using TileJSON instead of inline tiles ensures MapLibre properly handles tile loading.
    /// Example: "https://api.maptiler.com/tiles/contours-v2/tiles.json?key=..."
    var tileJSONURL: String { get }

    /// The tile URL template without authentication parameters.
    /// Example: "https://api.maptiler.com/tiles/contours-v2/{z}/{x}/{y}.pbf"
    var tileURLTemplate: String { get }

    /// The vector tile source layer name containing contour data.
    /// Example: "contour" for MapTiler (meters), "elevation" for Thunderforest.
    var sourceLayerIdentifier: String { get }

    /// The property name containing elevation value in meters.
    /// Example: "height" for MapTiler.
    var elevationProperty: String { get }

    /// Minimum zoom level for contour tiles.
    var minZoom: Int { get }

    /// Maximum zoom level for contour tiles.
    var maxZoom: Int { get }

    /// The host to match for adding authentication headers.
    /// Returns nil if authentication is handled via URL parameters.
    var authHost: String? { get }

    /// Returns the authorization header value if header-based auth is used.
    /// Returns nil if authentication is handled via URL parameters.
    func authorizationHeader() -> String?
}
