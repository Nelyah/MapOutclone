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
            centerLongitude = normalizeLongitude(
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
        if crossesAntimeridian {
            // Example: 170 to -170 should be 20 degrees, not 340.
            return (180.0 - southwest.longitude) + (northeast.longitude + 180.0)
        }
        return northeast.longitude - southwest.longitude
    }

    /// Returns one or two non-wrapping longitude intervals in [-180, 180].
    ///
    /// For wrapped bounds, this splits into [west, 180] and [-180, east].
    private func longitudeIntervals() -> [ClosedRange<Double>] {
        if crossesAntimeridian {
            return [southwest.longitude ... 180.0, -180.0 ... northeast.longitude]
        }
        return [southwest.longitude ... northeast.longitude]
    }

    /// Normalizes longitude into the inclusive [-180, 180] range.
    ///
    /// - Parameter longitude: Longitude value in degrees.
    /// - Returns: Normalized longitude.
    private func normalizeLongitude(_ longitude: Double) -> Double {
        var normalized = longitude.truncatingRemainder(dividingBy: 360.0)
        if normalized > 180.0 {
            normalized -= 360.0
        } else if normalized < -180.0 {
            normalized += 360.0
        }
        return normalized
    }
}
