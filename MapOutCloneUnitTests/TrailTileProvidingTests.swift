// MapOutCloneUnitTests/TrailTileProvidingTests.swift
import Foundation
import Testing

@Suite("TrailTileProviding Tests")
struct TrailTileProvidingTests {
    /// Verifies basic protocol fields and filters are available.
    @Test("MockTrailProvider conforms to protocol")
    func mockTrailProviderConformsToProtocol() {
        let provider: TrailTileProviding = MockTrailProvider()

        #expect(provider.tileSourceURL.isEmpty == false)
        #expect(provider.sourceLayer.isEmpty == false)
        #expect(provider.hikingFilter().isEmpty == false)
        #expect(provider.cyclingFilter().isEmpty == false)
        #expect(provider.horseFilter().isEmpty == false)
        // skiFilter can be nil for providers without ski data
    }

    /// Verifies providers declare at least one identity extraction strategy.
    @Test("Provider declares identity extraction strategy")
    func providerDeclaresIdentityExtractionStrategy() {
        let provider: TrailTileProviding = OpenFreeMapTrailProvider()

        #expect(!provider.featureIdentityStrategies.isEmpty)
    }

    /// Verifies strategy-driven extraction returns canonical identity values.
    @Test("Provider extracts identity from rendered feature attributes")
    func providerExtractsIdentityFromRenderedFeatureAttributes() {
        let provider: TrailTileProviding = OpenFreeMapTrailProvider()
        let attributes = RenderedFeatureAttributes(values: [
            "osm_id": "12345",
            "osm_type": "relation",
        ])

        let identities = provider.extractTrailIdentities(from: attributes)

        #expect(identities == [TrailFeatureIdentity(id: 12345, featureType: .relation)])
    }

    /// Verifies generic keys are ignored so matching stays on canonical OSM identity.
    @Test("Provider ignores generic id and type keys")
    func providerIgnoresGenericIdAndTypeKeys() {
        let provider: TrailTileProviding = OpenFreeMapTrailProvider()
        let attributes = RenderedFeatureAttributes(values: [
            "id": "12345",
            "type": "relation",
        ])

        let identities = provider.extractTrailIdentities(from: attributes)

        #expect(identities.isEmpty)
    }
}
