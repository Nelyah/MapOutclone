import CoreLocation
import Foundation

/// Estimates tile counts and download sizes for map regions.
///
/// Provides pure calculation functions for estimating the number of tiles
/// and approximate download size for a given geographic bounds and zoom range.
enum TileSizeEstimator {
    // MARK: - Constants

    /// Average tile size in bytes for estimation (conservative estimate).
    /// Typical vector tiles are 10-50KB, raster tiles 20-100KB.
    static let averageTileSizeBytes: Int64 = 25000 // ~25KB per tile

    /// Maximum zoom level for hillshade/DEM tiles.
    static let maxHillshadeZoom: Int = 14

    // MARK: - Size Estimation

    /// Estimates the total download size for a region.
    ///
    /// Calculates the number of tiles needed across all zoom levels from `minZoom` to `maxZoom`,
    /// including hillshade tiles, and multiplies by the average tile size.
    ///
    /// - Parameters:
    ///   - bounds: The geographic bounds of the region.
    ///   - minZoom: The minimum zoom level to download.
    ///   - maxZoom: The maximum zoom level to download.
    /// - Returns: The estimated size in bytes.
    static func estimateSize(bounds: CoordinateBounds, minZoom: Int, maxZoom: Int) -> Int64 {
        guard minZoom <= maxZoom else {
            return 0
        }

        var totalTiles: Int64 = 0

        // Count main map tiles
        for zoom in minZoom ... maxZoom {
            totalTiles += Int64(tileCount(bounds: bounds, zoom: zoom))
        }

        // Add hillshade tiles (DEM source) - roughly same coverage but lower max zoom
        let hillshadeMaxZoom = min(maxZoom, maxHillshadeZoom)
        for zoom in minZoom ... hillshadeMaxZoom {
            totalTiles += Int64(tileCount(bounds: bounds, zoom: zoom))
        }

        return totalTiles * averageTileSizeBytes
    }

    /// Calculates the number of tiles covering a bounds at a specific zoom level.
    ///
    /// Uses the Web Mercator tile scheme (OSM/Google standard) to convert
    /// geographic coordinates to tile coordinates.
    ///
    /// - Parameters:
    ///   - bounds: The geographic bounds to cover.
    ///   - zoom: The zoom level (0-22).
    /// - Returns: The number of tiles needed to cover the bounds.
    static func tileCount(bounds: CoordinateBounds, zoom: Int) -> Int {
        if bounds.southwest.latitude > bounds.northeast.latitude ||
            bounds.southwest.longitude > bounds.northeast.longitude
        {
            return 0
        }

        let tilesPerAxis = Double(1 << zoom) // 2^zoom

        // Convert longitude to tile X coordinates
        let minTileX = Int(floor((bounds.southwest.longitude + 180) / 360 * tilesPerAxis))
        let maxTileX = Int(floor((bounds.northeast.longitude + 180) / 360 * tilesPerAxis))

        // Convert latitude to tile Y coordinates (Mercator projection)
        // Note: In tile coordinates, Y increases southward
        let minTileY = latitudeToTileY(bounds.northeast.latitude, zoom: zoom)
        let maxTileY = latitudeToTileY(bounds.southwest.latitude, zoom: zoom)

        let width = abs(maxTileX - minTileX) + 1
        let height = abs(maxTileY - minTileY) + 1

        return width * height
    }

    /// Converts latitude to tile Y coordinate using Mercator projection.
    ///
    /// - Parameters:
    ///   - latitude: The latitude in degrees (-85.05 to 85.05).
    ///   - zoom: The zoom level.
    /// - Returns: The tile Y coordinate.
    static func latitudeToTileY(_ latitude: Double, zoom: Int) -> Int {
        let tilesPerAxis = Double(1 << zoom)
        let latRad = latitude * Double.pi / 180
        let tileY = (1 - log(tan(latRad) + 1 / cos(latRad)) / Double.pi) / 2 * tilesPerAxis
        return Int(floor(tileY))
    }

    /// Converts longitude to tile X coordinate.
    ///
    /// - Parameters:
    ///   - longitude: The longitude in degrees (-180 to 180).
    ///   - zoom: The zoom level.
    /// - Returns: The tile X coordinate.
    static func longitudeToTileX(_ longitude: Double, zoom: Int) -> Int {
        let tilesPerAxis = Double(1 << zoom)
        return Int(floor((longitude + 180) / 360 * tilesPerAxis))
    }
}
