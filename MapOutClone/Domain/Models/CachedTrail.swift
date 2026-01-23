import CoreLocation

/// Coordinate for trail geometry, optimized for Codable serialization.
///
/// Uses separate `lat` and `lon` properties instead of `CLLocationCoordinate2D`
/// for more efficient JSON encoding and smaller file sizes when storing
/// many coordinates in trail geometry arrays.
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

// MARK: - Spatial Extensions

extension CachedTrail {
    /// Perpendicular distance from point to nearest trail segment in meters.
    ///
    /// For trails with a single point, returns the distance to that point.
    /// For empty geometry, returns `.greatestFiniteMagnitude`.
    ///
    /// - Parameter point: The coordinate to measure distance from.
    /// - Returns: Distance in meters to the nearest point on the trail geometry.
    func distanceFromPoint(_ point: CLLocationCoordinate2D) -> Double {
        guard geometry.count >= 2 else {
            guard let first = geometry.first else { return .greatestFiniteMagnitude }
            return CLLocation(latitude: point.latitude, longitude: point.longitude)
                .distance(from: CLLocation(latitude: first.lat, longitude: first.lon))
        }

        var minDistance = Double.greatestFiniteMagnitude

        for index in 0 ..< (geometry.count - 1) {
            let segmentStart = geometry[index].clLocation
            let segmentEnd = geometry[index + 1].clLocation
            let dist = perpendicularDistance(from: point, to: segmentStart, segmentEnd)
            minDistance = min(minDistance, dist)
        }

        return minDistance
    }

    /// Fast check if point is within threshold distance of trail.
    ///
    /// Uses bounding box rejection first for performance, then calculates
    /// actual distance only if point is within expanded bounds.
    ///
    /// - Parameters:
    ///   - point: The coordinate to check.
    ///   - maxDistance: Maximum distance in meters (default 50m).
    /// - Returns: True if point is within maxDistance of any trail segment.
    func isNear(_ point: CLLocationCoordinate2D, maxDistance: Double = 50) -> Bool {
        // Quick bbox rejection with buffer
        // ~111km per degree latitude, so buffer in degrees = meters / 111000
        let bufferDegrees = maxDistance / 111_000
        let expandedBounds = CoordinateBounds(
            southwest: CLLocationCoordinate2D(
                latitude: bounds.southwest.latitude - bufferDegrees,
                longitude: bounds.southwest.longitude - bufferDegrees
            ),
            northeast: CLLocationCoordinate2D(
                latitude: bounds.northeast.latitude + bufferDegrees,
                longitude: bounds.northeast.longitude + bufferDegrees
            )
        )

        guard expandedBounds.contains(point) else { return false }
        return distanceFromPoint(point) <= maxDistance
    }

    /// Checks if this trail should be displayed given the current layer configuration.
    ///
    /// Returns true if the trail supports any activity that is currently enabled
    /// in the configuration.
    ///
    /// - Parameter config: The current map layer configuration.
    /// - Returns: True if the trail matches at least one enabled activity filter.
    func matches(_ config: MapLayerConfiguration) -> Bool {
        (config.hikingTrailsEnabled && supportsHiking) ||
            (config.cyclingTrailsEnabled && supportsCycling) ||
            (config.horseTrailsEnabled && supportsHorse) ||
            (config.skiTrailsEnabled && supportsSki)
    }

    /// Calculates perpendicular distance from a point to a line segment.
    ///
    /// Projects the point onto the line defined by the segment, clamping
    /// the projection to the segment endpoints if it falls outside.
    ///
    /// - Parameters:
    ///   - point: The point to measure from.
    ///   - segmentStart: Start coordinate of the line segment.
    ///   - segmentEnd: End coordinate of the line segment.
    /// - Returns: Distance in meters from point to nearest point on segment.
    private func perpendicularDistance(
        from point: CLLocationCoordinate2D,
        to segmentStart: CLLocationCoordinate2D,
        _ segmentEnd: CLLocationCoordinate2D
    ) -> Double {
        let pointLoc = CLLocation(latitude: point.latitude, longitude: point.longitude)
        let startLoc = CLLocation(latitude: segmentStart.latitude, longitude: segmentStart.longitude)
        let endLoc = CLLocation(latitude: segmentEnd.latitude, longitude: segmentEnd.longitude)

        let segmentLength = startLoc.distance(from: endLoc)
        guard segmentLength > 0 else {
            return pointLoc.distance(from: startLoc)
        }

        // Project point onto line segment using parametric form
        let deltaLon = segmentEnd.longitude - segmentStart.longitude
        let deltaLat = segmentEnd.latitude - segmentStart.latitude

        // Parameter t represents position along segment: 0 = start, 1 = end
        // Clamped to [0, 1] to stay within segment bounds
        let dotProduct = (point.longitude - segmentStart.longitude) * deltaLon +
            (point.latitude - segmentStart.latitude) * deltaLat
        let lengthSquared = deltaLon * deltaLon + deltaLat * deltaLat
        let parameter = max(0, min(1, dotProduct / lengthSquared))

        let projectedLat = segmentStart.latitude + parameter * deltaLat
        let projectedLon = segmentStart.longitude + parameter * deltaLon
        let projectedLoc = CLLocation(latitude: projectedLat, longitude: projectedLon)

        return pointLoc.distance(from: projectedLoc)
    }
}
