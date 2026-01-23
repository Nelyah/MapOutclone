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

    // MARK: - Spatial Extension Tests

    @Test("isNear returns true for point within threshold")
    func isNearTrue() {
        let trail = CachedTrail(
            id: 1,
            isRelation: false,
            name: nil,
            geometry: [
                Coordinate(lat: 47.0, lon: 8.0),
                Coordinate(lat: 47.0, lon: 8.1),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.9, longitude: 7.9),
                northeast: CLLocationCoordinate2D(latitude: 47.1, longitude: 8.2)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // Point directly on trail line
        let onTrail = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.05)
        #expect(trail.isNear(onTrail, maxDistance: 50))
    }

    @Test("isNear returns false for distant point")
    func isNearFalse() {
        let trail = CachedTrail(
            id: 1,
            isRelation: false,
            name: nil,
            geometry: [
                Coordinate(lat: 47.0, lon: 8.0),
                Coordinate(lat: 47.0, lon: 8.1),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.9, longitude: 7.9),
                northeast: CLLocationCoordinate2D(latitude: 47.1, longitude: 8.2)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // Point far from trail
        let farAway = CLLocationCoordinate2D(latitude: 48.0, longitude: 9.0)
        #expect(!trail.isNear(farAway, maxDistance: 50))
    }

    @Test("distanceFromPoint calculates perpendicular distance to trail segment")
    func distanceFromPointCalculation() {
        // Trail running exactly along latitude 47.0 from lon 8.0 to 8.1
        let trail = CachedTrail(
            id: 1,
            isRelation: false,
            name: nil,
            geometry: [
                Coordinate(lat: 47.0, lon: 8.0),
                Coordinate(lat: 47.0, lon: 8.1),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 46.9, longitude: 7.9),
                northeast: CLLocationCoordinate2D(latitude: 47.1, longitude: 8.2)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // Point on the trail should have ~0 distance
        let onTrail = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.05)
        #expect(trail.distanceFromPoint(onTrail) < 1.0)

        // Point ~111m north of trail (0.001 degrees latitude)
        let nearTrail = CLLocationCoordinate2D(latitude: 47.001, longitude: 8.05)
        let distNear = trail.distanceFromPoint(nearTrail)
        #expect(distNear > 100 && distNear < 120)
    }

    @Test("matches respects MapLayerConfiguration for hiking")
    func matchesConfigurationHiking() {
        let hikingTrail = CachedTrail(
            id: 1,
            isRelation: false,
            name: nil,
            geometry: [Coordinate(lat: 47.0, lon: 8.0)],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        #expect(hikingTrail.matches(config))

        config.hikingTrailsEnabled = false
        #expect(!hikingTrail.matches(config))
    }

    @Test("matches respects MapLayerConfiguration for cycling")
    func matchesConfigurationCycling() {
        let cyclingTrail = CachedTrail(
            id: 2,
            isRelation: false,
            name: nil,
            geometry: [Coordinate(lat: 47.0, lon: 8.0)],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
            ),
            supportsHiking: false,
            supportsCycling: true,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = true
        #expect(cyclingTrail.matches(config))

        config.cyclingTrailsEnabled = false
        #expect(!cyclingTrail.matches(config))
    }

    @Test("matches returns true if any supported activity is enabled")
    func matchesAnyActivity() {
        let multiActivityTrail = CachedTrail(
            id: 3,
            isRelation: false,
            name: nil,
            geometry: [Coordinate(lat: 47.0, lon: 8.0)],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
            ),
            supportsHiking: true,
            supportsCycling: true,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        #expect(!multiActivityTrail.matches(config))

        // Enabling just one should make it match
        config.cyclingTrailsEnabled = true
        #expect(multiActivityTrail.matches(config))
    }
}
