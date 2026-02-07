import CoreLocation
import Testing

@Suite("TrailFeatureIdentityMatcher Tests")
struct TrailFeatureIdentityMatcherTests {
    /// Verifies matcher keeps only trails whose id and type match rendered identities.
    @Test("Matcher filters by id and feature type")
    func matcherFiltersByIdentifierAndFeatureType() {
        let matcher = TrailFeatureIdentityMatcher()
        let trails = [
            makeTrail(id: 101, isRelation: false),
            makeTrail(id: 101, isRelation: true),
            makeTrail(id: 202, isRelation: false),
        ]
        let identities: Set<TrailFeatureIdentity> = [
            TrailFeatureIdentity(id: 101, featureType: .way),
            TrailFeatureIdentity(id: 202, featureType: .relation),
        ]

        let matched = matcher.matchingTrails(from: trails, identities: identities)

        #expect(matched == [makeTrail(id: 101, isRelation: false)])
    }

    /// Creates a deterministic trail for identity tests.
    ///
    /// - Parameters:
    ///   - id: OSM id.
    ///   - isRelation: Whether trail is relation-backed.
    /// - Returns: Stable cached trail value.
    private func makeTrail(id: Int64, isRelation: Bool) -> CachedTrail {
        let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
        return CachedTrail(
            id: id,
            isRelation: isRelation,
            name: nil,
            geometry: [Coordinate(lat: coordinate.latitude, lon: coordinate.longitude)],
            bounds: CoordinateBounds(
                southwest: coordinate,
                northeast: coordinate
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )
    }
}
