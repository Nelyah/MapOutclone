import CoreLocation
import Foundation

/// Overpass API query service for fetching trail data.
/// Following TileSizeEstimator pattern - enum with static methods.
enum OverpassQueryService {
    private static let endpoint = "https://overpass-api.de/api/interpreter"

    // MARK: - Public API

    /// Fetches trail data for a region from Overpass API.
    /// - Parameter bounds: The geographic bounds to fetch trails for.
    /// - Returns: Array of cached trails parsed from Overpass response.
    /// - Throws: OverpassError on network or parsing failure.
    static func fetchTrails(bounds: CoordinateBounds) async throws -> [CachedTrail] {
        let query = buildQuery(bounds: bounds)

        guard let url = URL(string: endpoint) else {
            throw OverpassError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        var components = URLComponents()
        components.queryItems = [URLQueryItem(name: "data", value: query)]
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("MapOutClone/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 60

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw OverpassError.invalidResponse
        }

        if http.statusCode == 429 {
            throw OverpassError.rateLimited
        }

        guard (200 ... 299).contains(http.statusCode) else {
            throw OverpassError.httpError(http.statusCode)
        }

        return try parseResponse(data)
    }

    /// Builds Overpass QL query for trail data in bounds.
    /// - Parameter bounds: The geographic bounds for the query.
    /// - Returns: Overpass QL query string.
    static func buildQuery(bounds: CoordinateBounds) -> String {
        let bbox = "\(bounds.southwest.latitude),\(bounds.southwest.longitude)," +
            "\(bounds.northeast.latitude),\(bounds.northeast.longitude)"
        return """
        [out:json][timeout:60];
        (
          way["highway"~"path|footway|cycleway|bridleway|track"](\(bbox));
          relation["route"~"hiking|foot|bicycle|mtb|horse"](\(bbox));
        );
        out body geom;
        """
    }

    /// Parses Overpass JSON response into CachedTrail array.
    /// - Parameter data: Raw JSON data from Overpass API.
    /// - Returns: Array of parsed CachedTrail objects.
    /// - Throws: OverpassError.parseError on JSON decoding failure.
    static func parseResponse(_ data: Data) throws -> [CachedTrail] {
        let response: OverpassResponse
        do {
            response = try JSONDecoder().decode(OverpassResponse.self, from: data)
        } catch {
            throw OverpassError.parseError(error.localizedDescription)
        }

        return response.elements.compactMap { element in
            parseElement(element)
        }
    }

    // MARK: - Private Helpers

    private static func parseElement(_ element: OverpassElement) -> CachedTrail? {
        let geometry: [Coordinate]

        if let geom = element.geometry {
            geometry = geom.map { Coordinate(lat: $0.lat, lon: $0.lon) }
        } else if let members = element.members {
            // Relation: combine geometry from all way members
            geometry = members.flatMap { member in
                member.geometry?.map { Coordinate(lat: $0.lat, lon: $0.lon) } ?? []
            }
        } else {
            return nil
        }

        guard !geometry.isEmpty else { return nil }

        let bounds = computeBounds(geometry)
        let activities = parseActivityTypes(element.tags)

        return CachedTrail(
            id: element.id,
            isRelation: element.type == "relation",
            name: element.tags?["name"],
            geometry: geometry,
            bounds: bounds,
            supportsHiking: activities.hiking,
            supportsCycling: activities.cycling,
            supportsHorse: activities.horse,
            supportsSki: activities.ski,
            tags: element.tags
        )
    }

    private static func computeBounds(_ geometry: [Coordinate]) -> CoordinateBounds {
        let lats = geometry.map(\.lat)
        let lons = geometry.map(\.lon)
        return CoordinateBounds(
            southwest: CLLocationCoordinate2D(
                latitude: lats.min() ?? 0,
                longitude: lons.min() ?? 0
            ),
            northeast: CLLocationCoordinate2D(
                latitude: lats.max() ?? 0,
                longitude: lons.max() ?? 0
            )
        )
    }

    /// Determines activity type support from OSM tags.
    ///
    /// Checks highway, route, and access tags to determine which activities
    /// the trail supports. Defaults to hiking if no specific tags match.
    ///
    /// - Parameter tags: Dictionary of OSM tags.
    /// - Returns: ActivitySupport with flags for each activity type.
    private static func parseActivityTypes(_ tags: [String: String]?) -> ActivitySupport {
        guard let tags else { return ActivitySupport(hiking: true) }

        let highway = tags["highway"] ?? ""
        let route = tags["route"] ?? ""
        let foot = tags["foot"] ?? ""
        let bicycle = tags["bicycle"] ?? ""
        let horse = tags["horse"] ?? ""

        var hiking = highway == "path" || highway == "footway" || highway == "steps" ||
            route == "hiking" || route == "foot" ||
            foot == "yes" || foot == "designated"

        let cycling = highway == "cycleway" || route == "bicycle" || route == "mtb" ||
            bicycle == "yes" || bicycle == "designated"

        let horseRiding = highway == "bridleway" || route == "horse" ||
            horse == "yes" || horse == "designated"

        let ski = route == "ski" || route == "piste"

        // Default to hiking if nothing else matches
        if !hiking, !cycling, !horseRiding, !ski {
            hiking = true
        }

        return ActivitySupport(hiking: hiking, cycling: cycling, horse: horseRiding, ski: ski)
    }
}

// MARK: - Activity Support

/// Parsed activity type support from OSM tags.
private struct ActivitySupport {
    let hiking: Bool
    let cycling: Bool
    let horse: Bool
    let ski: Bool

    init(hiking: Bool = false, cycling: Bool = false, horse: Bool = false, ski: Bool = false) {
        self.hiking = hiking
        self.cycling = cycling
        self.horse = horse
        self.ski = ski
    }
}

// MARK: - Error Types

/// Overpass API error types.
enum OverpassError: Error, LocalizedError {
    case invalidResponse
    case rateLimited
    case httpError(Int)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "Invalid response from Overpass API"
        case .rateLimited:
            "Overpass API rate limit exceeded"
        case let .httpError(code):
            "Overpass API returned HTTP \(code)"
        case let .parseError(message):
            "Failed to parse Overpass response: \(message)"
        }
    }
}

// MARK: - Response DTOs

/// Root response from Overpass API.
private struct OverpassResponse: Decodable {
    let elements: [OverpassElement]
}

/// Individual element (way or relation) from Overpass response.
private struct OverpassElement: Decodable {
    let type: String
    let id: Int64
    let tags: [String: String]?
    let geometry: [OverpassGeometry]?
    let members: [OverpassMember]?
}

/// Geometry point from Overpass response.
private struct OverpassGeometry: Decodable {
    let lat: Double
    let lon: Double
}

/// Relation member from Overpass response.
private struct OverpassMember: Decodable {
    let type: String
    let geometry: [OverpassGeometry]?
}
