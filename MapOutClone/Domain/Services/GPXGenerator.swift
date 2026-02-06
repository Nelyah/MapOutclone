import Foundation

/// Generates GPX 1.1 track files from trail data.
///
/// GPX (GPS Exchange Format) is a standard XML schema for GPS data interchange.
/// This generator produces GPX 1.1 compliant files suitable for import into
/// hiking apps, GPS devices, and mapping software.
enum GPXGenerator {
    /// Generates GPX data from trail geometry.
    ///
    /// Elevation data is matched to geometry points using distance-based interpolation
    /// rather than array index correspondence. This handles the common case where
    /// elevation samples (at fixed meter intervals) and geometry points have different
    /// array lengths.
    ///
    /// - Parameters:
    ///   - trail: Trail to export containing geometry and metadata.
    ///   - elevations: Optional elevation profile as (distance, elevation) pairs.
    ///                 Each pair maps a distance along the trail (in meters) to an
    ///                 elevation value. The array need not match geometry length.
    /// - Returns: GPX file data as UTF-8 encoded XML.
    static func generate(
        from trail: CachedTrail,
        elevations: [(distance: Double, elevation: Double)]? = nil
    ) -> Data {
        let name = escapeXML(trail.name ?? "Unnamed trail")

        var gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="MapOutClone"
             xmlns="http://www.topografix.com/GPX/1/1">
          <metadata>
            <name>\(name)</name>
          </metadata>
          <trk>
            <name>\(name)</name>
            <trkseg>

        """

        let cumulativeDistances = Self.cumulativeDistances(for: trail.geometry)

        for (index, coord) in trail.geometry.enumerated() {
            let eleString = if let elevations, !elevations.isEmpty {
                "\n        <ele>\(Int(Self.interpolateElevation(at: cumulativeDistances[index], elevations: elevations)))</ele>"
            } else {
                ""
            }
            gpx += "      <trkpt lat=\"\(coord.lat)\" lon=\"\(coord.lon)\">\(eleString)\n      </trkpt>\n"
        }

        gpx += """
            </trkseg>
          </trk>
        </gpx>
        """

        return gpx.data(using: .utf8) ?? Data()
    }

    /// Computes cumulative distances along the trail geometry in meters.
    ///
    /// Returns an array with the same length as geometry, where each element
    /// is the cumulative distance from the start to that geometry point.
    ///
    /// - Parameter geometry: Array of coordinates forming the trail.
    /// - Returns: Array of cumulative distances in meters.
    static func cumulativeDistances(for geometry: [Coordinate]) -> [Double] {
        guard !geometry.isEmpty else { return [] }

        var distances = [0.0]
        var cumulative = 0.0

        for index in 0 ..< (geometry.count - 1) {
            let start = geometry[index]
            let end = geometry[index + 1]
            let deltaX = (end.lon - start.lon) * cos((start.lat + end.lat) / 2.0 * .pi / 180.0) * 111_319.5
            let deltaY = (end.lat - start.lat) * 111_319.5
            cumulative += sqrt(deltaX * deltaX + deltaY * deltaY)
            distances.append(cumulative)
        }

        return distances
    }

    /// Interpolates elevation at a given distance along the trail.
    ///
    /// Finds the two nearest elevation samples by distance and linearly
    /// interpolates between them. If the distance is before the first sample
    /// or after the last sample, returns the nearest sample's elevation.
    ///
    /// - Parameters:
    ///   - distance: Distance along the trail in meters.
    ///   - elevations: Elevation profile as (distance, elevation) pairs, sorted by distance.
    /// - Returns: Interpolated elevation in meters.
    static func interpolateElevation(
        at distance: Double,
        elevations: [(distance: Double, elevation: Double)]
    ) -> Double {
        guard !elevations.isEmpty else { return 0 }
        guard elevations.count > 1 else { return elevations[0].elevation }

        // Before first sample
        if distance <= elevations[0].distance {
            return elevations[0].elevation
        }

        // After last sample
        if distance >= elevations[elevations.count - 1].distance {
            return elevations[elevations.count - 1].elevation
        }

        // Find the two bracketing samples and interpolate
        for index in 0 ..< (elevations.count - 1) {
            let current = elevations[index]
            let next = elevations[index + 1]

            if distance >= current.distance, distance <= next.distance {
                let segmentLength = next.distance - current.distance
                if segmentLength < 1e-10 {
                    return current.elevation
                }
                let ratio = (distance - current.distance) / segmentLength
                return current.elevation + ratio * (next.elevation - current.elevation)
            }
        }

        // Fallback: return last elevation
        return elevations[elevations.count - 1].elevation
    }

    /// Escapes XML special characters to prevent injection and malformed output.
    ///
    /// - Parameter string: Raw string potentially containing special characters.
    /// - Returns: XML-safe string with entities escaped.
    private static func escapeXML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
