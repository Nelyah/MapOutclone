import Foundation

/// Represents the available map styles for the application.
/// Designed to be extensible for future styles (satellite, outdoor, 3D terrain).
enum MapStyle: String, CaseIterable, Identifiable, Equatable, Codable {
    case standard
    case terrain

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard:
            "Standard"
        case .terrain:
            "Terrain"
        }
    }

    /// The raster tile URL template for styles that use XYZ tiles.
    /// Returns nil for styles that use a style JSON URL instead.
    var tileURL: String? {
        switch self {
        case .standard:
            nil
        case .terrain:
            "https://tile.opentopomap.org/{z}/{x}/{y}.png"
        }
    }

    /// The MapLibre style JSON URL for vector-based styles.
    /// Returns nil for styles that use raster tiles directly.
    var styleURL: URL? {
        switch self {
        case .standard:
            URL(string: "https://tiles.openfreemap.org/styles/liberty")
        case .terrain:
            nil
        }
    }

    /// Attribution text required by the tile provider's license.
    var attribution: String? {
        switch self {
        case .standard:
            nil
        case .terrain:
            "© OpenTopoMap (CC-BY-SA)"
        }
    }

    /// Whether this style uses raster tiles (XYZ) instead of a vector style JSON.
    var usesRasterTiles: Bool {
        tileURL != nil
    }
}
