// MapOutCloneUnitTests/TrailTileProvidingTests.swift
import Foundation
import Testing

@Suite("TrailTileProviding Tests")
struct TrailTileProvidingTests {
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
}
