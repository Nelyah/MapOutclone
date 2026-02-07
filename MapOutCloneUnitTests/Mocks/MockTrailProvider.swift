// MapOutCloneUnitTests/Mocks/MockTrailProvider.swift
import Foundation

/// Mock trail provider for unit tests.
struct MockTrailProvider: TrailTileProviding {
    var tileSourceURL: String = "https://example.com/tiles"
    var sourceLayer: String = "transportation"

    var hikingFilterValue: [Any] = ["==", "foot", "yes"]
    var cyclingFilterValue: [Any] = ["==", "bicycle", "yes"]
    var horseFilterValue: [Any] = ["==", "horse", "yes"]
    var skiFilterValue: [Any]?
    var featureIdentityStrategiesValue: [TrailFeatureIdentityExtractionStrategy] = [
        TrailFeatureIdentityExtractionStrategy(
            idKeys: ["osm_id"],
            typeKeys: ["osm_type"],
            defaultType: .way
        ),
    ]

    func hikingFilter() -> [Any] { hikingFilterValue }
    func cyclingFilter() -> [Any] { cyclingFilterValue }
    func horseFilter() -> [Any] { horseFilterValue }
    func skiFilter() -> [Any]? { skiFilterValue }
    var featureIdentityStrategies: [TrailFeatureIdentityExtractionStrategy] { featureIdentityStrategiesValue }
}
