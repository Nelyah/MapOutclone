import Foundation

/// Generates GPX 1.1 track files from trail data.
///
/// GPX (GPS Exchange Format) is a standard XML schema for GPS data interchange.
/// This generator produces GPX 1.1 compliant files suitable for import into
/// hiking apps, GPS devices, and mapping software.
enum GPXGenerator {
    /// Generates GPX data from trail geometry.
    ///
    /// - Parameters:
    ///   - trail: Trail to export containing geometry and metadata.
    ///   - elevations: Optional elevation profile as (distance, elevation) pairs.
    ///                 The array indices should correspond to trail geometry indices.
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

        for (index, coord) in trail.geometry.enumerated() {
            let eleString: String
            if let elevations, index < elevations.count {
                eleString = "\n        <ele>\(Int(elevations[index].elevation))</ele>"
            } else {
                eleString = ""
            }
            gpx += "      <trkpt lat=\"\(coord.lat)\" lon=\"\(coord.lon)\">\(eleString)\n      </trkpt>\n"
        }

        gpx += """
            </trkseg>
          </trk>
        </gpx>
        """

        // swiftlint:disable:next force_unwrapping
        return gpx.data(using: .utf8)!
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
