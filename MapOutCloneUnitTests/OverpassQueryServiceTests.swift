import CoreLocation
import Foundation
import Testing

@Suite("OverpassQueryService Tests")
struct OverpassQueryServiceTests {
    @Test("Query contains correct bbox format")
    func queryFormat() {
        let bounds = CoordinateBounds(
            southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
            northeast: CLLocationCoordinate2D(latitude: 47.5, longitude: 8.5)
        )

        let query = OverpassQueryService.buildQuery(bounds: bounds)

        #expect(query.contains("47.0,8.0,47.5,8.5"))
        #expect(query.contains("[out:json]"))
        #expect(query.contains("highway"))
        #expect(query.contains("route"))
    }

    @Test("Query splits antimeridian-crossing bounds into two bboxes")
    func queryFormatAntimeridian() {
        let bounds = CoordinateBounds(
            southwest: CLLocationCoordinate2D(latitude: 10.0, longitude: 170.0),
            northeast: CLLocationCoordinate2D(latitude: 11.0, longitude: -170.0)
        )

        let query = OverpassQueryService.buildQuery(bounds: bounds)

        #expect(query.contains("10.0,170.0,11.0,180.0"))
        #expect(query.contains("10.0,-180.0,11.0,-170.0"))
        #expect(!query.contains("10.0,170.0,11.0,-170.0"))
    }

    @Test("Parse response extracts trails correctly")
    func parseResponse() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "way",
              "id": 123456789,
              "tags": {
                "highway": "path",
                "name": "Mountain Trail",
                "surface": "gravel"
              },
              "geometry": [
                {"lat": 47.0, "lon": 8.0},
                {"lat": 47.1, "lon": 8.1}
              ]
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].id == 123_456_789)
        #expect(trails[0].name == "Mountain Trail")
        #expect(trails[0].geometry.count == 2)
        #expect(trails[0].supportsHiking == true)
        #expect(trails[0].tags?["surface"] == "gravel")
    }

    @Test("Parse response handles relation type")
    func parseRelation() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "relation",
              "id": 987654,
              "tags": {
                "route": "hiking",
                "name": "Long Distance Trail"
              },
              "members": [
                {
                  "type": "way",
                  "geometry": [
                    {"lat": 47.0, "lon": 8.0},
                    {"lat": 47.2, "lon": 8.2}
                  ]
                }
              ]
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].isRelation == true)
        #expect(trails[0].supportsHiking == true)
    }

    @Test("Parse response skips elements without geometry")
    func parseSkipsEmptyGeometry() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "way",
              "id": 111,
              "tags": {
                "highway": "path"
              }
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.isEmpty)
    }

    @Test("Activity types parsed correctly for cycling")
    func activityTypesCycling() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "way",
              "id": 222,
              "tags": {
                "highway": "cycleway"
              },
              "geometry": [
                {"lat": 47.0, "lon": 8.0}
              ]
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].supportsCycling == true)
        #expect(trails[0].supportsHiking == false)
    }

    @Test("Parse response computes wrapped bounds for dateline crossing geometry")
    func parseResponseUsesWrappedBoundsForDatelineGeometry() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "way",
              "id": 444,
              "tags": {
                "highway": "path"
              },
              "geometry": [
                {"lat": 10.0, "lon": 179.5},
                {"lat": 10.1, "lon": -179.5}
              ]
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)
        #expect(trails.count == 1)

        let center = trails[0].bounds.center
        #expect(abs(abs(center.longitude) - 180.0) < 1.0)
        #expect(trails[0].bounds.contains(CLLocationCoordinate2D(latitude: 10.05, longitude: 179.75)))
        #expect(trails[0].bounds.contains(CLLocationCoordinate2D(latitude: 10.05, longitude: -179.75)))
        #expect(!trails[0].bounds.contains(CLLocationCoordinate2D(latitude: 10.05, longitude: 0.0)))
    }

    @Test("Activity types parsed correctly for bridleway")
    func activityTypesBridleway() throws {
        let json = Data("""
        {
          "elements": [
            {
              "type": "way",
              "id": 333,
              "tags": {
                "highway": "bridleway"
              },
              "geometry": [
                {"lat": 47.0, "lon": 8.0}
              ]
            }
          ]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].supportsHorse == true)
    }

    @Test("Activity types parsed correctly for foot=designated")
    func footDesignatedIsHiking() throws {
        let json = Data("""
        {
            "elements": [{
                "type": "way",
                "id": 999,
                "tags": {"foot": "designated", "highway": "track"},
                "geometry": [{"lat": 47.0, "lon": 8.0}, {"lat": 47.1, "lon": 8.1}]
            }]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].supportsHiking == true)
        #expect(trails[0].supportsCycling == false)
    }

    @Test("Parse response throws on invalid JSON")
    func parseResponseThrowsOnInvalidJSON() {
        let invalidJSON = Data("not valid json".utf8)

        #expect(throws: OverpassError.self) {
            try OverpassQueryService.parseResponse(invalidJSON)
        }
    }

    @Test("Parse response handles empty elements array")
    func parseResponseHandlesEmptyElements() throws {
        let json = Data("""
        {
          "elements": []
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)
        #expect(trails.isEmpty)
    }

    @Test("OverpassError descriptions are non-empty")
    func errorDescriptionsNonEmpty() {
        let errors: [OverpassError] = [
            .invalidResponse,
            .rateLimited,
            .httpError(503),
            .parseError("test"),
        ]

        for error in errors {
            #expect(error.errorDescription != nil)
            #expect(!error.errorDescription!.isEmpty)
        }
    }

    @Test("Activity types parsed correctly for bicycle=yes")
    func bicycleYesIsCycling() throws {
        let json = Data("""
        {
            "elements": [{
                "type": "way",
                "id": 888,
                "tags": {"bicycle": "yes", "highway": "track"},
                "geometry": [{"lat": 47.0, "lon": 8.0}, {"lat": 47.1, "lon": 8.1}]
            }]
        }
        """.utf8)

        let trails = try OverpassQueryService.parseResponse(json)

        #expect(trails.count == 1)
        #expect(trails[0].supportsCycling == true)
    }
}
