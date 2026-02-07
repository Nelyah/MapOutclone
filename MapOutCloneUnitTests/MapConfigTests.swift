import CoreLocation
import Foundation
import Testing

/// Tests for MapConfig - the single source of truth for map configuration.
@Suite("MapConfig Tests")
struct MapConfigTests {
    // MARK: - Default Location Tests

    @Test("Default center is in Switzerland")
    func defaultCenterIsInSwitzerland() {
        let center = MapConfig.defaultCenter

        // Switzerland coordinates roughly: lat 45.8-47.8, lon 5.9-10.5
        #expect(center.latitude >= 45.0 && center.latitude <= 48.0)
        #expect(center.longitude >= 5.0 && center.longitude <= 11.0)
    }

    @Test("Default center has expected coordinates")
    func defaultCenterHasExpectedCoordinates() {
        #expect(MapConfig.defaultCenter.latitude == 46.8)
        #expect(MapConfig.defaultCenter.longitude == 8.2)
    }

    @Test("Initial zoom is reasonable")
    func initialZoomIsReasonable() {
        // Zoom 8 shows a region roughly 100km across
        #expect(MapConfig.initialZoom >= 1)
        #expect(MapConfig.initialZoom <= 20)
        #expect(MapConfig.initialZoom == 8)
    }

    // MARK: - Zoom Limit Tests

    @Test("Max map zoom is 17")
    func maxMapZoomIsSeventeen() {
        #expect(MapConfig.maxMapZoom == 17)
    }

    @Test("Max offline download zoom is 17")
    func maxOfflineDownloadZoomIsSeventeen() {
        #expect(MapConfig.maxOfflineDownloadZoom == 17)
    }

    @Test("Max map zoom equals max offline zoom")
    func maxZoomsAreEqual() {
        // With overzoom enabled, both should be the same
        #expect(MapConfig.maxMapZoom == MapConfig.maxOfflineDownloadZoom)
    }

    @Test("Max zoom allows street-level detail")
    func maxZoomAllowsStreetLevel() {
        // Zoom 17+ provides street-level detail
        #expect(MapConfig.maxMapZoom >= 17)
    }

    // MARK: - Grayscale Threshold Tests

    @Test("Grayscale threshold is 10")
    func grayscaleThresholdIsTen() {
        #expect(MapConfig.grayscaleThreshold == 10)
    }

    @Test("Grayscale threshold is less than max zoom")
    func grayscaleThresholdLessThanMaxZoom() {
        // Grayscale activates before max zoom, so there's a range where it shows
        #expect(MapConfig.grayscaleThreshold < MapConfig.maxMapZoom)
    }

    @Test("Grayscale threshold is greater than initial zoom")
    func grayscaleThresholdGreaterThanInitialZoom() {
        // User should be able to zoom in before seeing grayscale
        #expect(MapConfig.grayscaleThreshold > MapConfig.initialZoom)
    }

    @Test("Offline bounds inset epsilon is tiny and positive")
    func offlineBoundsInsetEpsilonIsTinyAndPositive() {
        #expect(MapConfig.offlineBoundsInsetEpsilon > 0)
        #expect(MapConfig.offlineBoundsInsetEpsilon < 1e-6)
    }

    // MARK: - Consistency Tests

    @Test("All zoom values are positive")
    func allZoomValuesArePositive() {
        #expect(MapConfig.initialZoom > 0)
        #expect(MapConfig.maxMapZoom > 0)
        #expect(MapConfig.maxOfflineDownloadZoom > 0)
        #expect(MapConfig.grayscaleThreshold > 0)
    }

    @Test("Zoom values are in ascending order")
    func zoomValuesInAscendingOrder() {
        #expect(MapConfig.initialZoom < MapConfig.grayscaleThreshold)
        #expect(MapConfig.grayscaleThreshold < MapConfig.maxMapZoom)
    }
}
