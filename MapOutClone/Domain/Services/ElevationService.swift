import CoreLocation
import Foundation

/// Service for generating elevation profiles from DEM tiles.
///
/// Uses AWS Terrain Tiles (Terrarium format) cached by MLNOfflineStorage.
/// This allows elevation profile generation to work offline after
/// the region has been downloaded.
///
enum ElevationService {
    /// Tile URL template for AWS Terrain Tiles (Terrarium encoding).
    static let tileURLTemplate =
        "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"

    /// Zoom level for elevation queries (z14 = ~30m resolution).
    static let queryZoom = 14

    /// Standard tile size in pixels.
    static let tileSize = 256

    // MARK: - Terrarium Decoding

    /// Decodes Terrarium RGB to elevation in meters.
    ///
    /// Terrarium encoding formula: elevation = (red * 256 + green + blue / 256) - 32768
    /// This allows encoding elevations from -32768m to +32767m with ~0.1m precision.
    ///
    /// - Parameters:
    ///   - red: Red channel value (0-255).
    ///   - green: Green channel value (0-255).
    ///   - blue: Blue channel value (0-255).
    /// - Returns: Elevation in meters.
    static func decodeTerrarium(red: UInt8, green: UInt8, blue: UInt8) -> Double {
        (Double(red) * 256.0 + Double(green) + Double(blue) / 256.0) - 32768.0
    }

    // MARK: - Geometry Sampling

    /// Samples points along trail geometry at given interval.
    ///
    /// Returns array of (distance along trail, coordinate) pairs.
    /// The first point is always at distance 0, and the last geometry
    /// point is always included even if it doesn't fall exactly on an interval.
    ///
    /// - Parameters:
    ///   - geometry: Array of coordinates forming the trail.
    ///   - interval: Sampling interval in meters.
    /// - Returns: Array of (distance, coordinate) tuples.
    static func samplePoints(
        _ geometry: [Coordinate],
        interval: Double
    ) -> [(distance: Double, coordinate: CLLocationCoordinate2D)] {
        guard !geometry.isEmpty else { return [] }

        guard geometry.count >= 2 else {
            if let first = geometry.first {
                return [(0, first.clLocation)]
            }
            return []
        }

        var samples: [(Double, CLLocationCoordinate2D)] = []
        var cumulativeDistance: Double = 0
        var nextSampleDistance: Double = 0

        // Always include first point
        samples.append((0, geometry[0].clLocation))
        nextSampleDistance = interval

        for index in 0 ..< (geometry.count - 1) {
            let fromCoord = geometry[index].clLocation
            let toCoord = geometry[index + 1].clLocation
            let segmentLength = CLLocation(latitude: fromCoord.latitude, longitude: fromCoord.longitude)
                .distance(from: CLLocation(latitude: toCoord.latitude, longitude: toCoord.longitude))

            // Skip zero-length segments to avoid division by zero
            // (e.g., duplicate consecutive geometry points)
            if segmentLength < 1e-10 {
                continue
            }

            let segmentEnd = cumulativeDistance + segmentLength

            while nextSampleDistance <= segmentEnd {
                let ratio = (nextSampleDistance - cumulativeDistance) / segmentLength
                let lat = fromCoord.latitude + ratio * (toCoord.latitude - fromCoord.latitude)
                let lon = fromCoord.longitude + ratio * (toCoord.longitude - fromCoord.longitude)
                samples.append((nextSampleDistance, CLLocationCoordinate2D(latitude: lat, longitude: lon)))
                nextSampleDistance += interval
            }

            cumulativeDistance = segmentEnd
        }

        // Always include last point if not already included
        if let last = geometry.last {
            let lastSample = samples.last
            if lastSample == nil || abs(lastSample!.0 - cumulativeDistance) > 1 {
                samples.append((cumulativeDistance, last.clLocation))
            }
        }

        return samples
    }

    // MARK: - Tile Coordinates

    /// Calculates tile coordinates for a geographic coordinate at given zoom level.
    ///
    /// Uses Web Mercator projection (EPSG:3857) as used by most tile servers.
    ///
    /// - Parameters:
    ///   - coordinate: Geographic coordinate.
    ///   - zoom: Zoom level (0-22).
    /// - Returns: Tuple of (tileX, tileY).
    static func tileCoordinates(
        for coordinate: CLLocationCoordinate2D,
        zoom: Int
    ) -> (x: Int, y: Int) {
        let tilesPerAxis = pow(2.0, Double(zoom))
        let tileX = Int(floor((coordinate.longitude + 180.0) / 360.0 * tilesPerAxis))

        let latRad = coordinate.latitude * .pi / 180.0
        let tileY = Int(floor((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0 * tilesPerAxis))

        return (tileX, tileY)
    }

    /// Calculates pixel position within a tile for a geographic coordinate.
    ///
    /// - Parameters:
    ///   - coordinate: Geographic coordinate.
    ///   - zoom: Zoom level.
    ///   - tileSize: Size of tile in pixels (typically 256).
    /// - Returns: Tuple of (pixelX, pixelY) within the tile.
    static func pixelPositionInTile(
        for coordinate: CLLocationCoordinate2D,
        zoom: Int,
        tileSize: Int = 256
    ) -> (x: Int, y: Int) {
        let tilesPerAxis = pow(2.0, Double(zoom))

        // Calculate exact tile position (including fractional part)
        let exactTileX = (coordinate.longitude + 180.0) / 360.0 * tilesPerAxis
        let latRad = coordinate.latitude * .pi / 180.0
        let exactTileY = (1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0 * tilesPerAxis

        // Get fractional part and convert to pixel position
        let fractionX = exactTileX - floor(exactTileX)
        let fractionY = exactTileY - floor(exactTileY)

        let pixelX = Int(fractionX * Double(tileSize))
        let pixelY = Int(fractionY * Double(tileSize))

        return (pixelX, pixelY)
    }

    // MARK: - Profile Generation

    /// Generates elevation profile for trail geometry.
    ///
    /// Samples at approximately `sampleInterval` meters along trail.
    /// Note: This requires DEM tiles to be cached (downloaded with offline pack).
    /// If tiles are not available, returns nil elevations.
    ///
    /// - Parameters:
    ///   - trail: The trail to generate profile for.
    ///   - sampleInterval: Distance between samples in meters (default 50m).
    /// - Returns: Array of (distance, elevation) pairs.
    /// - Throws: If tile reading fails.
    static func generateProfile(
        for trail: CachedTrail,
        sampleInterval: Double = 50
    ) async throws -> [(distance: Double, elevation: Double)] {
        let samples = samplePoints(trail.geometry, interval: sampleInterval)

        var profile: [(Double, Double)] = []
        for (distance, coord) in samples {
            if let elevation = try await getElevation(at: coord) {
                profile.append((distance, elevation))
            }
        }
        return profile
    }

    /// Gets elevation at coordinate from cached DEM tiles.
    ///
    /// Returns nil if tile not cached.
    ///
    /// - Note: **STUB** — This method currently always returns `nil`. Full DEM tile
    ///   reading requires MLNOfflineStorage integration with MapLibre, which has not
    ///   yet been implemented. Any UI displaying elevation data should handle the `nil`
    ///   case gracefully (e.g., show "No elevation data available").
    ///
    /// - Parameter coord: Geographic coordinate.
    /// - Returns: Elevation in meters, or nil if tile not available.
    /// - Throws: If tile reading fails.
    static func getElevation(at coord: CLLocationCoordinate2D) async throws -> Double? {
        // TODO: Implement DEM tile reading via MLNOfflineStorage integration
        // This stub returns nil until MapLibre tile cache access is available.
        _ = tileCoordinates(for: coord, zoom: queryZoom)
        return nil
    }
}
