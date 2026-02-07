import Foundation

/// Matches cached trails against rendered feature identity candidates.
struct TrailFeatureIdentityMatcher {
    /// Filters trails to those whose OSM identity matches any rendered identity.
    ///
    /// - Parameters:
    ///   - trails: Candidate cached trails.
    ///   - identities: Rendered identity candidates extracted at tap-time.
    /// - Returns: Trails whose `id + type` matches a rendered identity candidate.
    func matchingTrails(
        from trails: [CachedTrail],
        identities: Set<TrailFeatureIdentity>
    ) -> [CachedTrail] {
        guard !identities.isEmpty else { return [] }

        return trails.filter { trail in
            identities.contains(
                TrailFeatureIdentity(
                    id: trail.id,
                    featureType: trail.isRelation ? .relation : .way
                )
            )
        }
    }
}
