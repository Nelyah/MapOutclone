import CoreGraphics
import CoreLocation

/// Represents a geographic bounding box defined by southwest and northeast corners.
struct CoordinateBounds: Codable, Equatable, Hashable {
    let southwest: Coordinate
    let northeast: Coordinate

    /// A simple coordinate that is Codable (unlike CLLocationCoordinate2D).
    struct Coordinate: Codable, Equatable, Hashable {
        let latitude: Double
        let longitude: Double

        init(latitude: Double, longitude: Double) {
            self.latitude = latitude
            self.longitude = longitude
        }

        init(_ coordinate: CLLocationCoordinate2D) {
            latitude = coordinate.latitude
            longitude = coordinate.longitude
        }

        var clLocationCoordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
    }

    init(southwest: Coordinate, northeast: Coordinate) {
        self.southwest = southwest
        self.northeast = northeast
    }

    init(southwest: CLLocationCoordinate2D, northeast: CLLocationCoordinate2D) {
        self.southwest = Coordinate(southwest)
        self.northeast = Coordinate(northeast)
    }

    /// The center coordinate of the bounds.
    var center: CLLocationCoordinate2D {
        let centerLongitude: Double
        if crossesAntimeridian {
            // For wrapped bounds (for example, 170 to -170), treat the east
            // edge as +360 when averaging, then normalize back into [-180, 180].
            let eastLongitudeAdjusted = northeast.longitude + 360.0
            centerLongitude = GeoTileMath.normalizeLongitude180(
                (southwest.longitude + eastLongitudeAdjusted) / 2.0
            )
        } else {
            centerLongitude = (southwest.longitude + northeast.longitude) / 2
        }

        return CLLocationCoordinate2D(
            latitude: (southwest.latitude + northeast.latitude) / 2,
            longitude: centerLongitude
        )
    }

    /// Checks if a coordinate is within the bounds.
    func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
        guard coordinate.latitude >= southwest.latitude,
              coordinate.latitude <= northeast.latitude
        else {
            return false
        }

        if crossesAntimeridian {
            return coordinate.longitude >= southwest.longitude ||
                coordinate.longitude <= northeast.longitude
        }

        return coordinate.longitude >= southwest.longitude &&
            coordinate.longitude <= northeast.longitude
    }

    /// Checks if this bounds intersects with another bounds.
    func intersects(_ other: CoordinateBounds) -> Bool {
        // Two rectangles intersect if they overlap in both dimensions
        let latOverlap = southwest.latitude <= other.northeast.latitude &&
            northeast.latitude >= other.southwest.latitude
        let lonOverlap = longitudeIntervals().contains { left in
            other.longitudeIntervals().contains { right in
                left.lowerBound <= right.upperBound &&
                    left.upperBound >= right.lowerBound
            }
        }
        return latOverlap && lonOverlap
    }

    /// Returns bounds inset inward by the same epsilon on all sides.
    ///
    /// This is used to avoid boundary-inclusive intersection semantics from
    /// accidentally including adjacent tiles that only touch along an edge or
    /// corner. When the inset would invert bounds, the original bounds are
    /// returned unchanged.
    ///
    /// - Parameter epsilon: Amount in degrees to inset each edge inward.
    /// - Returns: Inset bounds, or original bounds if inset is non-positive or invalid.
    func inset(by epsilon: Double) -> CoordinateBounds {
        guard epsilon > 0 else { return self }

        let insetSouth = southwest.latitude + epsilon
        let insetNorth = northeast.latitude - epsilon
        let insetWest = southwest.longitude + epsilon
        let insetEast = northeast.longitude - epsilon

        guard insetSouth < insetNorth else {
            return self
        }

        let insetBounds = CoordinateBounds(
            southwest: Coordinate(latitude: insetSouth, longitude: insetWest),
            northeast: Coordinate(latitude: insetNorth, longitude: insetEast)
        )

        // Wrapped bounds may have west > east while still valid.
        guard insetBounds.longitudeSpanDegrees > 0 else {
            return self
        }

        return insetBounds
    }

    /// Approximate area in square kilometers.
    var approximateAreaKm2: Double {
        let latDiff = northeast.latitude - southwest.latitude
        let lonDiff = longitudeSpanDegrees

        // Approximate conversion at mid-latitude
        let midLat = (southwest.latitude + northeast.latitude) / 2
        let latKm = latDiff * 111.0 // ~111 km per degree latitude
        let lonKm = lonDiff * 111.0 * cos(midLat * .pi / 180) // Adjust for latitude

        return abs(latKm * lonKm)
    }

    /// Whether longitude bounds wrap across the antimeridian.
    private var crossesAntimeridian: Bool {
        southwest.longitude > northeast.longitude
    }

    /// Longitudinal span in degrees, using wrapped semantics when crossing antimeridian.
    private var longitudeSpanDegrees: Double {
        GeoTileMath.longitudeSpan(
            west: southwest.longitude,
            east: northeast.longitude
        )
    }

    /// Returns one or two non-wrapping longitude intervals in [-180, 180].
    ///
    /// For wrapped bounds, this splits into [west, 180] and [-180, east].
    private func longitudeIntervals() -> [ClosedRange<Double>] {
        GeoTileMath.longitudeIntervalRanges(
            west: southwest.longitude,
            east: northeast.longitude
        )
    }
}

/// Shared geographic and Web Mercator tile math helpers.
///
/// Centralizes longitude normalization, antimeridian handling, and tile-index
/// calculations to avoid divergent implementations across models/services.
enum GeoTileMath {
    /// Maximum latitude representable by Web Mercator projection.
    static let maxMercatorLatitude = 85.051129

    /// Returns number of tiles per axis for a zoom level.
    ///
    /// - Parameter zoom: Slippy map zoom level.
    /// - Returns: Tile count on one axis (`2^zoom`).
    static func tileCount(for zoom: Int) -> Int {
        1 << zoom
    }

    /// Returns number of tiles per axis as `Double`.
    ///
    /// - Parameter zoom: Slippy map zoom level.
    /// - Returns: Tile count on one axis as floating-point.
    static func tileCountDouble(for zoom: Int) -> Double {
        Double(tileCount(for: zoom))
    }

    /// Returns the maximum valid tile index for a zoom level.
    ///
    /// - Parameter zoom: Slippy map zoom level.
    /// - Returns: Maximum tile index (`2^zoom - 1`).
    static func maxTileIndex(for zoom: Int) -> Int {
        tileCount(for: zoom) - 1
    }

    /// Clamps latitude into the valid Web Mercator range.
    ///
    /// - Parameter latitude: Latitude in degrees.
    /// - Returns: Clamped latitude.
    static func clampedMercatorLatitude(_ latitude: Double) -> Double {
        min(max(latitude, -maxMercatorLatitude), maxMercatorLatitude)
    }

    /// Clamps longitude into the inclusive `[-180, 180]` range.
    ///
    /// - Parameter longitude: Longitude in degrees.
    /// - Returns: Clamped longitude.
    static func clampedLongitude180(_ longitude: Double) -> Double {
        min(max(longitude, -180.0), 180.0)
    }

    /// Normalizes longitude into the `[-180, 180]` range.
    ///
    /// - Parameter longitude: Longitude in degrees.
    /// - Returns: Normalized longitude.
    static func normalizeLongitude180(_ longitude: Double) -> Double {
        var normalized = longitude.truncatingRemainder(dividingBy: 360.0)
        if normalized > 180.0 {
            normalized -= 360.0
        } else if normalized < -180.0 {
            normalized += 360.0
        }
        return normalized
    }

    /// Normalizes longitude into the `[0, 360)` range.
    ///
    /// - Parameter longitude: Longitude in degrees.
    /// - Returns: Normalized longitude.
    static func normalizeLongitude360(_ longitude: Double) -> Double {
        var normalized = longitude.truncatingRemainder(dividingBy: 360.0)
        if normalized < 0 {
            normalized += 360.0
        }
        return normalized
    }

    /// Calculates exact tile position (fractional indices) for a coordinate.
    ///
    /// - Parameters:
    ///   - coordinate: Geographic coordinate.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Fractional tile coordinates.
    static func exactTilePosition(
        for coordinate: CLLocationCoordinate2D,
        zoom: Int
    ) -> (x: Double, y: Double) {
        let tileCount = tileCountDouble(for: zoom)
        let longitude = clampedLongitude180(coordinate.longitude)
        let latitude = clampedMercatorLatitude(coordinate.latitude)
        let latitudeRadians = latitude * .pi / 180.0

        let tileX = (longitude + 180.0) / 360.0 * tileCount
        let tileY = (1.0 - log(tan(latitudeRadians) + 1.0 / cos(latitudeRadians)) / .pi) / 2.0 * tileCount
        return (tileX, tileY)
    }

    /// Calculates clamped integer tile coordinates for a coordinate.
    ///
    /// - Parameters:
    ///   - coordinate: Geographic coordinate.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Tile indices clamped into valid range.
    static func tileCoordinates(
        for coordinate: CLLocationCoordinate2D,
        zoom: Int
    ) -> (x: Int, y: Int) {
        let exact = exactTilePosition(for: coordinate, zoom: zoom)
        let maxTile = maxTileIndex(for: zoom)
        let tileX = min(max(Int(floor(exact.x)), 0), maxTile)
        let tileY = min(max(Int(floor(exact.y)), 0), maxTile)
        return (tileX, tileY)
    }

    /// Converts longitude to clamped tile x-index.
    ///
    /// - Parameters:
    ///   - longitude: Longitude in degrees.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Tile x-index in valid range.
    static func clampedTileX(for longitude: Double, zoom: Int) -> Int {
        let tileCount = tileCountDouble(for: zoom)
        let rawTileX = Int(floor((clampedLongitude180(longitude) + 180.0) / 360.0 * tileCount))
        return min(max(rawTileX, 0), maxTileIndex(for: zoom))
    }

    /// Converts latitude to clamped tile y-index.
    ///
    /// - Parameters:
    ///   - latitude: Latitude in degrees.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Tile y-index in valid range.
    static func clampedTileY(for latitude: Double, zoom: Int) -> Int {
        let clampedLatitude = clampedMercatorLatitude(latitude)
        let latitudeRadians = clampedLatitude * .pi / 180.0
        let tileCount = tileCountDouble(for: zoom)
        let rawTileY = Int(floor((1.0 - log(tan(latitudeRadians) + 1.0 / cos(latitudeRadians)) / .pi) / 2.0 * tileCount))
        return min(max(rawTileY, 0), maxTileIndex(for: zoom))
    }

    /// Returns non-wrapping longitude intervals for bounds.
    ///
    /// - Parameters:
    ///   - west: Western longitude.
    ///   - east: Eastern longitude.
    /// - Returns: One interval for normal bounds, two for antimeridian-wrapped bounds.
    static func longitudeIntervals(
        west: Double,
        east: Double
    ) -> [(west: Double, east: Double)] {
        let clampedWest = clampedLongitude180(west)
        let clampedEast = clampedLongitude180(east)
        if clampedWest <= clampedEast {
            return [(clampedWest, clampedEast)]
        }
        return [(clampedWest, 180.0), (-180.0, clampedEast)]
    }

    /// Returns closed-range representation of non-wrapping longitude intervals.
    ///
    /// - Parameters:
    ///   - west: Western longitude.
    ///   - east: Eastern longitude.
    /// - Returns: One or two longitude ranges in `[-180, 180]`.
    static func longitudeIntervalRanges(
        west: Double,
        east: Double
    ) -> [ClosedRange<Double>] {
        longitudeIntervals(west: west, east: east).map { $0.west ... $0.east }
    }

    /// Returns longitudinal span in degrees using wrapped semantics when shorter.
    ///
    /// - Parameters:
    ///   - west: Western longitude.
    ///   - east: Eastern longitude.
    /// - Returns: Positive span in degrees.
    static func longitudeSpan(west: Double, east: Double) -> Double {
        let clampedWest = clampedLongitude180(west)
        let clampedEast = clampedLongitude180(east)
        if clampedWest <= clampedEast {
            return clampedEast - clampedWest
        }
        return (180.0 - clampedWest) + (clampedEast + 180.0)
    }

    /// Returns tile x ranges for a longitude span at a zoom level.
    ///
    /// - Parameters:
    ///   - westLongitude: Western longitude edge.
    ///   - eastLongitude: Eastern longitude edge.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: One or two ranges covering the interval.
    static func tileXRanges(
        westLongitude: Double,
        eastLongitude: Double,
        zoom: Int
    ) -> [ClosedRange<Int>] {
        let westTile = clampedTileX(for: westLongitude, zoom: zoom)
        let eastTile = clampedTileX(for: eastLongitude, zoom: zoom)
        let clampedWest = clampedLongitude180(westLongitude)
        let clampedEast = clampedLongitude180(eastLongitude)

        if clampedWest <= clampedEast {
            return [westTile ... eastTile]
        }

        return [westTile ... maxTileIndex(for: zoom), 0 ... eastTile]
    }

    /// Returns tile y range for latitude bounds at a zoom level.
    ///
    /// - Parameters:
    ///   - southLatitude: Southern latitude.
    ///   - northLatitude: Northern latitude.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Tile y range, or `nil` when invalid.
    static func tileYRange(
        southLatitude: Double,
        northLatitude: Double,
        zoom: Int
    ) -> ClosedRange<Int>? {
        let south = min(southLatitude, northLatitude)
        let north = max(southLatitude, northLatitude)
        let minTileY = clampedTileY(for: north, zoom: zoom)
        let maxTileY = clampedTileY(for: south, zoom: zoom)
        guard minTileY <= maxTileY else { return nil }
        return minTileY ... maxTileY
    }

    /// Calculates number of tiles covered by latitude/longitude bounds.
    ///
    /// Handles antimeridian-wrapped longitudes by summing split intervals.
    ///
    /// - Parameters:
    ///   - south: Southern latitude.
    ///   - north: Northern latitude.
    ///   - west: Western longitude.
    ///   - east: Eastern longitude.
    ///   - zoom: Slippy map zoom level.
    /// - Returns: Tile count.
    static func mercatorTileCount(
        south: Double,
        north: Double,
        west: Double,
        east: Double,
        zoom: Int
    ) -> Int {
        guard let yRange = tileYRange(
            southLatitude: south,
            northLatitude: north,
            zoom: zoom
        ) else {
            return 1
        }

        let yCount = yRange.upperBound - yRange.lowerBound + 1
        let xCount = tileXRanges(
            westLongitude: west,
            eastLongitude: east,
            zoom: zoom
        ).reduce(0) { total, range in
            total + (range.upperBound - range.lowerBound + 1)
        }

        return max(1, xCount * yCount)
    }

    /// Finds shortest longitude interval containing all longitudes.
    ///
    /// The returned interval may wrap (`west > east`) when this yields a smaller span.
    ///
    /// - Parameter longitudes: Longitude list in degrees.
    /// - Returns: `(west, east)` bounds in `[-180, 180]`.
    static func minimalLongitudeRange(for longitudes: [Double]) -> (west: Double, east: Double) {
        guard !longitudes.isEmpty else {
            return (0.0, 0.0)
        }

        let normalized = longitudes.map { longitude in
            normalizeLongitude360(longitude)
        }.sorted()
        if normalized.count == 1 {
            let value = normalizeLongitude180(normalized[0])
            return (value, value)
        }

        var largestGap = -1.0
        var gapStartIndex = 0

        for index in 0 ..< (normalized.count - 1) {
            let gap = normalized[index + 1] - normalized[index]
            if gap > largestGap {
                largestGap = gap
                gapStartIndex = index
            }
        }

        let wrapGap = normalized[0] + 360.0 - normalized[normalized.count - 1]
        if wrapGap > largestGap {
            gapStartIndex = normalized.count - 1
        }

        let startIndex = (gapStartIndex + 1) % normalized.count
        let endIndex = gapStartIndex
        return (
            west: normalizeLongitude180(normalized[startIndex]),
            east: normalizeLongitude180(normalized[endIndex])
        )
    }
}

/// Shared helpers for converting geographic bounds into on-screen quadrilaterals.
enum MapScreenGeometry {
    /// Represents a four-corner screen-space quadrilateral.
    struct Quadrilateral {
        /// Four corner points in order: NW, NE, SE, SW.
        let corners: [CGPoint]

        /// Bounding box containing all corners.
        var boundingBox: CGRect {
            guard !corners.isEmpty else { return .zero }
            let xCoordinates = corners.map(\.x)
            let yCoordinates = corners.map(\.y)
            let minX = xCoordinates.min() ?? 0
            let maxX = xCoordinates.max() ?? 0
            let minY = yCoordinates.min() ?? 0
            let maxY = yCoordinates.max() ?? 0
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        }

        /// Arithmetic center of all corner points.
        var center: CGPoint {
            guard !corners.isEmpty else { return .zero }
            let sumX = corners.reduce(0) { $0 + $1.x }
            let sumY = corners.reduce(0) { $0 + $1.y }
            return CGPoint(x: sumX / CGFloat(corners.count), y: sumY / CGFloat(corners.count))
        }

        /// Returns whether a point lies inside the quadrilateral.
        ///
        /// Uses ray-casting with a polygon winding of four corners.
        ///
        /// - Parameter point: Point in screen coordinates.
        /// - Returns: `true` when point is inside polygon.
        func contains(_ point: CGPoint) -> Bool {
            guard corners.count >= 3 else { return false }

            var inside = false
            var previousIndex = corners.count - 1

            for currentIndex in corners.indices {
                let current = corners[currentIndex]
                let previous = corners[previousIndex]

                let intersectsYBand = (current.y > point.y) != (previous.y > point.y)
                if intersectsYBand {
                    let slope = (previous.x - current.x) / (previous.y - current.y)
                    let xAtPointY = slope * (point.y - current.y) + current.x
                    if point.x < xAtPointY {
                        inside.toggle()
                    }
                }

                previousIndex = currentIndex
            }

            return inside
        }
    }

    /// Returns geographic corner coordinates for bounds in NW/NE/SE/SW order.
    ///
    /// - Parameter bounds: Geographic bounds.
    /// - Returns: Four corners in NW/NE/SE/SW order.
    static func coordinateCorners(for bounds: CoordinateBounds) -> [CLLocationCoordinate2D] {
        [
            CLLocationCoordinate2D(
                latitude: bounds.northeast.latitude,
                longitude: bounds.southwest.longitude
            ),
            CLLocationCoordinate2D(
                latitude: bounds.northeast.latitude,
                longitude: bounds.northeast.longitude
            ),
            CLLocationCoordinate2D(
                latitude: bounds.southwest.latitude,
                longitude: bounds.northeast.longitude
            ),
            CLLocationCoordinate2D(
                latitude: bounds.southwest.latitude,
                longitude: bounds.southwest.longitude
            ),
        ]
    }

    /// Converts geographic bounds to screen corners using provided converter.
    ///
    /// - Parameters:
    ///   - bounds: Geographic bounds.
    ///   - converter: Coordinate-to-point conversion function.
    /// - Returns: Four screen points in NW/NE/SE/SW order.
    static func screenCorners(
        for bounds: CoordinateBounds,
        converter: (CLLocationCoordinate2D) -> CGPoint
    ) -> [CGPoint] {
        coordinateCorners(for: bounds).map(converter)
    }
}
