import CoreLocation
import Foundation
import Testing

@Suite("CachedTrail Tests")
struct CachedTrailTests {
    @Test("Coordinate converts to CLLocationCoordinate2D")
    func coordinateConversion() {
        let coord = Coordinate(lat: 47.5, lon: 8.5)
        let clCoord = coord.clLocation

        #expect(clCoord.latitude == 47.5)
        #expect(clCoord.longitude == 8.5)
    }

    @Test("CachedTrail is Codable")
    func codableRoundTrip() throws {
        let trail = CachedTrail(
            id: 123_456,
            isRelation: false,
            name: "Test Trail",
            geometry: [
                Coordinate(lat: 47.0, lon: 8.0),
                Coordinate(lat: 47.1, lon: 8.1),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.1, longitude: 8.1)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: ["surface": "gravel"]
        )

        let data = try JSONEncoder().encode(trail)
        let decoded = try JSONDecoder().decode(CachedTrail.self, from: data)

        #expect(decoded.id == trail.id)
        #expect(decoded.name == trail.name)
        #expect(decoded.geometry.count == 2)
        #expect(decoded.supportsHiking == true)
    }

    @Test("Distance calculates cumulative path length")
    func distanceCalculation() {
        // ~11.1 km between two points 0.1 degrees apart at equator
        let trail = CachedTrail(
            id: 1,
            isRelation: false,
            name: nil,
            geometry: [
                Coordinate(lat: 0.0, lon: 0.0),
                Coordinate(lat: 0.0, lon: 0.1),
                Coordinate(lat: 0.0, lon: 0.2),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0),
                northeast: CLLocationCoordinate2D(latitude: 0.0, longitude: 0.2)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // Each 0.1 degree is ~11.1 km at equator, two segments = ~22.2 km
        #expect(trail.distance > 22000)
        #expect(trail.distance < 23000)
    }
}
