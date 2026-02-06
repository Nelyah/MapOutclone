import CoreLocation
import Foundation
import Testing

@Suite("GPXGenerator Tests")
struct GPXGeneratorTests {
    @Test("Generates valid GPX 1.1 document")
    func validGPX() {
        let trail = CachedTrail(
            id: 123,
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
            tags: nil
        )

        let gpxData = GPXGenerator.generate(from: trail)
        let gpx = String(data: gpxData, encoding: .utf8)!

        #expect(gpx.contains("<?xml version=\"1.0\""))
        #expect(gpx.contains("<gpx version=\"1.1\""))
        #expect(gpx.contains("<name>Test Trail</name>"))
        #expect(gpx.contains("<trkpt lat=\"47.0\" lon=\"8.0\""))
        #expect(gpx.contains("<trkpt lat=\"47.1\" lon=\"8.1\""))
        #expect(gpx.contains("</gpx>"))
    }

    @Test("Handles unnamed trails")
    func unnamedTrail() {
        let trail = CachedTrail(
            id: 456,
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

        let gpxData = GPXGenerator.generate(from: trail)
        let gpx = String(data: gpxData, encoding: .utf8)!

        #expect(gpx.contains("<name>Unnamed trail</name>"))
    }

    @Test("Includes elevation when provided")
    func withElevation() {
        let trail = CachedTrail(
            id: 789,
            isRelation: false,
            name: "Elevated Trail",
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
            tags: nil
        )

        let elevations = [
            (distance: 0.0, elevation: 500.0),
            (distance: 1000.0, elevation: 600.0),
        ]

        let gpxData = GPXGenerator.generate(from: trail, elevations: elevations)
        let gpx = String(data: gpxData, encoding: .utf8)!

        #expect(gpx.contains("<ele>500"))
        #expect(gpx.contains("<ele>600"))
    }

    @Test("Handles elevation array shorter than geometry without crash")
    func elevationsShorterThanGeometry() {
        // 10 geometry points but only 5 elevation samples (at fixed meter intervals).
        // The old index-based approach would either crash (index out of bounds)
        // or silently skip elevations for later geometry points.
        let trail = CachedTrail(
            id: 1010,
            isRelation: false,
            name: "Mismatch Trail",
            geometry: (0 ..< 10).map { idx in
                Coordinate(lat: 47.0 + Double(idx) * 0.001, lon: 8.0 + Double(idx) * 0.001)
            },
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.009, longitude: 8.009)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // 5 elevation samples at 50m intervals: 0m, 50m, 100m, 150m, 200m
        let elevations: [(distance: Double, elevation: Double)] = [
            (distance: 0.0, elevation: 500.0),
            (distance: 50.0, elevation: 520.0),
            (distance: 100.0, elevation: 540.0),
            (distance: 150.0, elevation: 560.0),
            (distance: 200.0, elevation: 580.0),
        ]

        // This should not crash and should produce valid GPX with elevation for all points
        let gpxData = GPXGenerator.generate(from: trail, elevations: elevations)
        let gpx = String(data: gpxData, encoding: .utf8)!

        // All 10 geometry points should have elevation elements
        let eleCount = gpx.components(separatedBy: "<ele>").count - 1
        #expect(eleCount == 10, "All geometry points should have interpolated elevation")

        // First point should have elevation 500
        #expect(gpx.contains("<ele>500"))
    }

    @Test("Handles elevation array longer than geometry")
    func elevationsLongerThanGeometry() {
        // 2 geometry points but many more elevation samples
        let trail = CachedTrail(
            id: 1011,
            isRelation: false,
            name: "Short Trail",
            geometry: [
                Coordinate(lat: 47.0, lon: 8.0),
                Coordinate(lat: 47.001, lon: 8.001),
            ],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.001, longitude: 8.001)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )

        // 20 elevation samples far exceeding geometry count
        let elevations: [(distance: Double, elevation: Double)] = (0 ..< 20).map { idx in
            (distance: Double(idx) * 10.0, elevation: 500.0 + Double(idx) * 5.0)
        }

        let gpxData = GPXGenerator.generate(from: trail, elevations: elevations)
        let gpx = String(data: gpxData, encoding: .utf8)!

        // Both geometry points should have elevation
        let eleCount = gpx.components(separatedBy: "<ele>").count - 1
        #expect(eleCount == 2)
        #expect(gpx.contains("<ele>500"))
    }

    @Test("Cumulative distances computes correct values")
    func cumulativeDistances() {
        let geometry = [
            Coordinate(lat: 0.0, lon: 0.0),
            Coordinate(lat: 0.0, lon: 0.0), // duplicate point
            Coordinate(lat: 0.0, lon: 0.001),
        ]

        let distances = GPXGenerator.cumulativeDistances(for: geometry)

        #expect(distances.count == 3)
        #expect(distances[0] == 0.0)
        // Distance from duplicate point should be 0
        #expect(distances[1] == 0.0)
        // Last distance should be positive
        #expect(distances[2] > 0)
    }

    @Test("Interpolate elevation returns correct mid-point value")
    func interpolateElevation() {
        let elevations: [(distance: Double, elevation: Double)] = [
            (distance: 0.0, elevation: 100.0),
            (distance: 100.0, elevation: 200.0),
        ]

        // Midpoint should interpolate to 150
        let mid = GPXGenerator.interpolateElevation(at: 50.0, elevations: elevations)
        #expect(abs(mid - 150.0) < 0.01)

        // Before first sample: clamp to first
        let before = GPXGenerator.interpolateElevation(at: -10.0, elevations: elevations)
        #expect(abs(before - 100.0) < 0.01)

        // After last sample: clamp to last
        let after = GPXGenerator.interpolateElevation(at: 200.0, elevations: elevations)
        #expect(abs(after - 200.0) < 0.01)
    }

    @Test("Escapes XML special characters in trail name")
    func escapesXMLCharacters() {
        let trail = CachedTrail(
            id: 999,
            isRelation: false,
            name: "Trail <with> & \"special\" 'chars'",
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

        let gpxData = GPXGenerator.generate(from: trail)
        let gpx = String(data: gpxData, encoding: .utf8)!

        #expect(gpx.contains("&lt;with&gt;"))
        #expect(gpx.contains("&amp;"))
        #expect(gpx.contains("&quot;special&quot;"))
        #expect(gpx.contains("&apos;chars&apos;"))
    }
}
