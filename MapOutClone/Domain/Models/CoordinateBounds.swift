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
        CLLocationCoordinate2D(
            latitude: (southwest.latitude + northeast.latitude) / 2,
            longitude: (southwest.longitude + northeast.longitude) / 2
        )
    }

    /// Checks if a coordinate is within the bounds.
    func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
        coordinate.latitude >= southwest.latitude &&
            coordinate.latitude <= northeast.latitude &&
            coordinate.longitude >= southwest.longitude &&
            coordinate.longitude <= northeast.longitude
    }

    /// Checks if this bounds intersects with another bounds.
    func intersects(_ other: CoordinateBounds) -> Bool {
        // Two rectangles intersect if they overlap in both dimensions
        let latOverlap = southwest.latitude <= other.northeast.latitude &&
            northeast.latitude >= other.southwest.latitude
        let lonOverlap = southwest.longitude <= other.northeast.longitude &&
            northeast.longitude >= other.southwest.longitude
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

        guard insetSouth < insetNorth, insetWest < insetEast else {
            return self
        }

        return CoordinateBounds(
            southwest: Coordinate(latitude: insetSouth, longitude: insetWest),
            northeast: Coordinate(latitude: insetNorth, longitude: insetEast)
        )
    }

    /// Approximate area in square kilometers.
    var approximateAreaKm2: Double {
        let latDiff = northeast.latitude - southwest.latitude
        let lonDiff = northeast.longitude - southwest.longitude

        // Approximate conversion at mid-latitude
        let midLat = (southwest.latitude + northeast.latitude) / 2
        let latKm = latDiff * 111.0 // ~111 km per degree latitude
        let lonKm = lonDiff * 111.0 * cos(midLat * .pi / 180) // Adjust for latitude

        return abs(latKm * lonKm)
    }
}
