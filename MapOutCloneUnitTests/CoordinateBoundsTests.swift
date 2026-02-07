import CoreLocation
import Testing

@Suite("CoordinateBounds Tests")
struct CoordinateBoundsTests {
    // MARK: - Initialization Tests

    @Test("Can create bounds with coordinates")
    func canCreateBoundsWithCoordinates() {
        let southwest = CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0)
        let northeast = CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        let bounds = CoordinateBounds(southwest: southwest, northeast: northeast)

        #expect(bounds.southwest.latitude == 46.0)
        #expect(bounds.southwest.longitude == 7.0)
        #expect(bounds.northeast.latitude == 47.0)
        #expect(bounds.northeast.longitude == 8.0)
    }

    @Test("Can create bounds from CLLocationCoordinate2D")
    func canCreateBoundsFromCLLocationCoordinate2D() {
        let southwest = CLLocationCoordinate2D(latitude: 46.0, longitude: 7.0)
        let northeast = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
        let bounds = CoordinateBounds(southwest: southwest, northeast: northeast)

        #expect(bounds.southwest.latitude == 46.0)
        #expect(bounds.northeast.longitude == 8.0)
    }

    // MARK: - Center Calculation Tests

    @Test("Center is calculated correctly")
    func centerIsCalculatedCorrectly() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        #expect(bounds.center.latitude == 47.0)
        #expect(bounds.center.longitude == 8.0)
    }

    @Test("Center for antimeridian-crossing bounds is near dateline")
    func centerForAntimeridianCrossingBoundsIsNearDateline() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -5.0, longitude: 170.0),
            northeast: CoordinateBounds.Coordinate(latitude: 5.0, longitude: -170.0)
        )

        let center = bounds.center
        #expect(center.latitude == 0.0)
        #expect(abs(abs(center.longitude) - 180.0) < 0.0001)
    }

    // MARK: - Contains Tests

    @Test("Contains returns true for coordinate inside bounds")
    func containsReturnsTrueForCoordinateInsideBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let inside = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
        #expect(bounds.contains(inside))
    }

    @Test("Contains returns false for coordinate outside bounds")
    func containsReturnsFalseForCoordinateOutsideBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let outside = CLLocationCoordinate2D(latitude: 50.0, longitude: 8.0)
        #expect(!bounds.contains(outside))
    }

    @Test("Contains returns true for coordinate on boundary")
    func containsReturnsTrueForCoordinateOnBoundary() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let onBoundary = CLLocationCoordinate2D(latitude: 46.0, longitude: 8.0)
        #expect(bounds.contains(onBoundary))
    }

    @Test("Contains handles antimeridian crossing bounds")
    func containsHandlesAntimeridianCrossingBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -10.0, longitude: 170.0),
            northeast: CoordinateBounds.Coordinate(latitude: 10.0, longitude: -170.0)
        )

        #expect(bounds.contains(CLLocationCoordinate2D(latitude: 0.0, longitude: 175.0)))
        #expect(bounds.contains(CLLocationCoordinate2D(latitude: 0.0, longitude: -175.0)))
        #expect(!bounds.contains(CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0)))
    }

    // MARK: - Intersection Tests

    @Test("Overlapping bounds intersect")
    func overlappingBoundsIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0),
            northeast: CoordinateBounds.Coordinate(latitude: 49.0, longitude: 10.0)
        )

        #expect(bounds1.intersects(bounds2))
        #expect(bounds2.intersects(bounds1))
    }

    @Test("Non-overlapping bounds do not intersect")
    func nonOverlappingBoundsDoNotIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 10.0),
            northeast: CoordinateBounds.Coordinate(latitude: 51.0, longitude: 11.0)
        )

        #expect(!bounds1.intersects(bounds2))
        #expect(!bounds2.intersects(bounds1))
    }

    @Test("Adjacent bounds sharing edge intersect")
    func adjacentBoundsSharingEdgeIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Shares eastern edge with bounds1
        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 8.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 9.0)
        )

        #expect(bounds1.intersects(bounds2))
    }

    @Test("Bounds fully containing another intersect")
    func boundsFullyContainingAnotherIntersect() {
        let outer = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 6.0),
            northeast: CoordinateBounds.Coordinate(latitude: 49.0, longitude: 10.0)
        )

        let inner = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(outer.intersects(inner))
        #expect(inner.intersects(outer))
    }

    @Test("Bounds with only latitude overlap do not intersect")
    func boundsWithOnlyLatitudeOverlapDoNotIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 8.0)
        )

        // Same latitude range, different longitude
        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 10.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 11.0)
        )

        #expect(!bounds1.intersects(bounds2))
    }

    @Test("Bounds with only longitude overlap do not intersect")
    func boundsWithOnlyLongitudeOverlapDoNotIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 9.0)
        )

        // Same longitude range, different latitude
        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 50.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 51.0, longitude: 9.0)
        )

        #expect(!bounds1.intersects(bounds2))
    }

    @Test("Bounds sharing single corner point intersect")
    func boundsSharingSingleCornerPointIntersect() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        // Shares northeast corner with bounds1's southwest
        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        #expect(bounds1.intersects(bounds2))
    }

    @Test("Intersects handles antimeridian crossing bounds")
    func intersectsHandlesAntimeridianCrossingBounds() {
        let wrapping = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -10.0, longitude: 170.0),
            northeast: CoordinateBounds.Coordinate(latitude: 10.0, longitude: -170.0)
        )
        let nearDateline = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -5.0, longitude: 175.0),
            northeast: CoordinateBounds.Coordinate(latitude: 5.0, longitude: 179.0)
        )
        let farAway = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -5.0, longitude: 0.0),
            northeast: CoordinateBounds.Coordinate(latitude: 5.0, longitude: 5.0)
        )

        #expect(wrapping.intersects(nearDateline))
        #expect(!wrapping.intersects(farAway))
    }

    // MARK: - Inset Tests

    @Test("Inset shrinks bounds symmetrically")
    func insetShrinksBoundsSymmetrically() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let insetBounds = bounds.inset(by: 0.01)

        #expect(insetBounds.southwest.latitude == 46.01)
        #expect(insetBounds.southwest.longitude == 7.01)
        #expect(insetBounds.northeast.latitude == 46.99)
        #expect(insetBounds.northeast.longitude == 7.99)
    }

    @Test("Inset with non-positive epsilon returns original bounds")
    func insetWithNonPositiveEpsilonReturnsOriginalBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds.inset(by: 0) == bounds)
        #expect(bounds.inset(by: -0.01) == bounds)
    }

    @Test("Inset that would invert bounds returns original bounds")
    func insetThatWouldInvertBoundsReturnsOriginalBounds() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.01, longitude: 7.01)
        )

        #expect(bounds.inset(by: 0.01) == bounds)
    }

    // MARK: - Area Calculation Tests

    @Test("Approximate area is positive")
    func approximateAreaIsPositive() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds.approximateAreaKm2 > 0)
    }

    @Test("Larger bounds have larger area")
    func largerBoundsHaveLargerArea() {
        let smallBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        )

        let largeBounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 48.0, longitude: 9.0)
        )

        #expect(largeBounds.approximateAreaKm2 > smallBounds.approximateAreaKm2)
    }

    @Test("Antimeridian crossing area uses shortest longitudinal span")
    func antimeridianCrossingAreaUsesShortestLongitudinalSpan() {
        let wrapping = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -1.0, longitude: 170.0),
            northeast: CoordinateBounds.Coordinate(latitude: 1.0, longitude: -170.0)
        )
        let nonWrapping = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: -1.0, longitude: -10.0),
            northeast: CoordinateBounds.Coordinate(latitude: 1.0, longitude: 10.0)
        )

        #expect(wrapping.approximateAreaKm2 > 0)
        #expect(abs(wrapping.approximateAreaKm2 - nonWrapping.approximateAreaKm2) < 0.001)
    }

    // MARK: - Codable Tests

    @Test("Bounds can be encoded and decoded")
    func boundsCanBeEncodedAndDecoded() throws {
        let original = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(CoordinateBounds.self, from: data)

        #expect(decoded == original)
    }

    // MARK: - Equatable Tests

    @Test("Equal bounds are equal")
    func equalBoundsAreEqual() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds1 == bounds2)
    }

    @Test("Different bounds are not equal")
    func differentBoundsAreNotEqual() {
        let bounds1 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let bounds2 = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 45.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        #expect(bounds1 != bounds2)
    }
}

@Suite("CoordinateBounds.Coordinate Tests")
struct CoordinateTests {
    @Test("Coordinate can be created from CLLocationCoordinate2D")
    func coordinateCanBeCreatedFromCLLocationCoordinate2D() {
        let clCoordinate = CLLocationCoordinate2D(latitude: 46.5, longitude: 7.5)
        let coordinate = CoordinateBounds.Coordinate(clCoordinate)

        #expect(coordinate.latitude == 46.5)
        #expect(coordinate.longitude == 7.5)
    }

    @Test("Coordinate converts back to CLLocationCoordinate2D")
    func coordinateConvertsBackToCLLocationCoordinate2D() {
        let coordinate = CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
        let clCoordinate = coordinate.clLocationCoordinate

        #expect(clCoordinate.latitude == 46.5)
        #expect(clCoordinate.longitude == 7.5)
    }
}
