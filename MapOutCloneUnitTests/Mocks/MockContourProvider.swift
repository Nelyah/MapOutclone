import Foundation

/// Mock contour tile provider for testing.
///
/// Provides stub values that don't require actual API keys or network access.
struct MockContourProvider: ContourTileProviding {
    var tileJSONURL: String = "https://example.com/tiles.json"
    var tileURLTemplate: String = "https://example.com/{z}/{x}/{y}.pbf"
    var sourceLayerIdentifier: String = "contour"
    var elevationProperty: String = "height"
    var minZoom: Int = 9
    var maxZoom: Int = 14
    var authHost: String?

    func authorizationHeader() -> String? {
        nil
    }
}
