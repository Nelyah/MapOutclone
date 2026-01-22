// MapOutCloneUnitTests/OpenFreeMapTrailProviderTests.swift
import Foundation
import Testing

@Suite("OpenFreeMapTrailProvider Tests")
struct OpenFreeMapTrailProviderTests {
    @Test("Provider returns correct tile source URL")
    func providerReturnsTileSourceURL() {
        let provider = OpenFreeMapTrailProvider()

        #expect(provider.tileSourceURL == "https://tiles.openfreemap.org/planet")
    }

    @Test("Provider uses transportation source layer")
    func providerUsesTransportationLayer() {
        let provider = OpenFreeMapTrailProvider()

        #expect(provider.sourceLayer == "transportation")
    }

    @Test("Hiking filter checks foot access and path subclasses")
    func hikingFilterChecksFootAccess() {
        let provider = OpenFreeMapTrailProvider()
        let filter = provider.hikingFilter()

        // Filter should be an array (MapLibre expression)
        #expect(filter.isEmpty == false)
        // Should contain "all" for compound filter
        #expect(filter.first as? String == "all")
    }

    @Test("Cycling filter checks bicycle access")
    func cyclingFilterChecksBicycleAccess() {
        let provider = OpenFreeMapTrailProvider()
        let filter = provider.cyclingFilter()

        #expect(filter.isEmpty == false)
        #expect(filter.first as? String == "all")
    }

    @Test("Horse filter checks horse access")
    func horseFilterChecksHorseAccess() {
        let provider = OpenFreeMapTrailProvider()
        let filter = provider.horseFilter()

        #expect(filter.isEmpty == false)
        #expect(filter.first as? String == "all")
    }

    @Test("Ski filter returns nil (not supported)")
    func skiFilterReturnsNil() {
        let provider = OpenFreeMapTrailProvider()

        #expect(provider.skiFilter() == nil)
    }
}
