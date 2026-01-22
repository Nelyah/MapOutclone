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

/// Mock provider for testing - will be moved to Mocks folder later
struct MockTrailProvider: TrailTileProviding {
    var tileSourceURL: String { "https://example.com/tiles" }
    var sourceLayer: String { "transportation" }

    func hikingFilter() -> [Any] { ["==", "foot", "yes"] }
    func cyclingFilter() -> [Any] { ["==", "bicycle", "yes"] }
    func horseFilter() -> [Any] { ["==", "horse", "yes"] }
    func skiFilter() -> [Any]? { nil }
}
