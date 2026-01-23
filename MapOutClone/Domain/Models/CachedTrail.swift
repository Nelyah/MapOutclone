import CoreLocation

/// Coordinate for trail geometry, optimized for Codable serialization.
struct Coordinate: Codable, Equatable {
    let lat: Double
    let lon: Double

    /// Converts to CoreLocation coordinate.
    var clLocation: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

/// Trail data cached for offline use.
/// Pre-fetched from Overpass API during offline region download.
struct CachedTrail: Codable, Identifiable, Equatable {
    /// OSM way or relation ID.
    let id: Int64

    /// True if this represents an OSM relation (route), false for way.
    let isRelation: Bool

    /// Trail name from OSM tags (may be nil for unnamed paths).
    let name: String?

    /// Full trail geometry as coordinate array.
    let geometry: [Coordinate]

    /// Bounding box for fast spatial filtering.
    let bounds: CoordinateBounds

    /// Activity type support (from OSM highway/route tags).
    let supportsHiking: Bool
    let supportsCycling: Bool
    let supportsHorse: Bool
    let supportsSki: Bool

    /// Additional OSM tags (surface, width, etc).
    let tags: [String: String]?

    /// Cumulative distance along trail geometry in meters.
    var distance: Double {
        guard geometry.count >= 2 else { return 0 }

        var total: Double = 0
        for index in 0 ..< (geometry.count - 1) {
            let fromCoord = geometry[index].clLocation
            let toCoord = geometry[index + 1].clLocation
            total += CLLocation(latitude: fromCoord.latitude, longitude: fromCoord.longitude)
                .distance(from: CLLocation(latitude: toCoord.latitude, longitude: toCoord.longitude))
        }
        return total
    }
}
