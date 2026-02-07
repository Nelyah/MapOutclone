import Foundation

/// OSM feature kind used for trail identity matching.
enum TrailFeatureType: String, Equatable, Hashable, Sendable {
    /// OSM way feature.
    case way

    /// OSM relation feature.
    case relation

    /// Creates a normalized feature type from a raw string.
    ///
    /// - Parameter rawValue: Raw type value from rendered-feature attributes.
    /// - Returns: Parsed type when supported, otherwise `nil`.
    nonisolated static func normalized(from rawValue: String) -> TrailFeatureType? {
        switch rawValue.lowercased() {
        case "way":
            .way
        case "relation":
            .relation
        default:
            nil
        }
    }
}

/// Canonical identity for a rendered trail feature.
struct TrailFeatureIdentity: Equatable, Hashable, Sendable {
    /// OSM element identifier.
    let id: Int64

    /// OSM element kind.
    let featureType: TrailFeatureType

    /// Convenience parity with cached trail model.
    var isRelation: Bool { featureType == .relation }
}

/// Provider-declared extraction rule for trail feature identity.
struct TrailFeatureIdentityExtractionStrategy: Equatable, Sendable {
    /// Candidate attribute keys containing an OSM element id.
    let idKeys: [String]

    /// Candidate attribute keys containing OSM element type.
    let typeKeys: [String]

    /// Fallback feature type when type keys are missing/unparseable.
    let defaultType: TrailFeatureType
}
