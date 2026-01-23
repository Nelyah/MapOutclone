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
