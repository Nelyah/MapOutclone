import Foundation

/// Parses tile coordinates (z/x/y) from tile URLs.
enum TileURLParser {
    /// Tile coordinates extracted from a URL.
    struct TileCoordinates {
        let zoom: Int
        let tileX: Int
        let tileY: Int
    }

    /// Parses tile coordinates from a URL path.
    ///
    /// Expects pattern like: `/.../14/8529/5765.pbf` or `/.../14/8529/5765.png`
    ///
    /// - Parameter url: The URL to parse
    /// - Returns: Tile coordinates if parsing succeeded, nil otherwise
    static func parse(_ url: URL) -> TileCoordinates? {
        var path = url.path

        // Remove file extension
        if path.hasSuffix(".pbf") {
            path = String(path.dropLast(4))
        } else if path.hasSuffix(".png") {
            path = String(path.dropLast(4))
        } else {
            // Not a recognized tile format
            return nil
        }

        let components = path.split(separator: "/")

        // Need at least 3 path components for z/x/y
        guard components.count >= 3,
              let tileY = Int(components[components.count - 1]),
              let tileX = Int(components[components.count - 2]),
              let zoom = Int(components[components.count - 3])
        else { return nil }

        return TileCoordinates(zoom: zoom, tileX: tileX, tileY: tileY)
    }
}
