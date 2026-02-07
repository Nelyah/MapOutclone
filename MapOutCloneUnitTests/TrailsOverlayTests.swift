// MapOutCloneUnitTests/TrailsOverlayTests.swift
import Foundation
import Testing

@Suite("TrailsOverlay Tests")
struct TrailsOverlayTests {
    @Test("TrailsOverlay has correct identifiers")
    func trailsOverlayHasCorrectIdentifiers() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        #expect(overlay.overlayID == "trails")
        #expect(overlay.sourceID == SourceID.trails)
        #expect(overlay.layerIDs == [.trails]) // Single layer, not per-activity
        #expect(overlay.requiresProgrammaticSource == false)
    }

    @Test("TrailsOverlay generates valid source JSON")
    func trailsOverlayGeneratesValidSourceJSON() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let json = overlay.sourceJSON()

        #expect(json != nil)
        #expect(json?["type"] as? String == "vector")
        #expect(json?["url"] as? String == provider.tileSourceURL)
    }

    @Test("TrailsOverlay generates single layer")
    func trailsOverlayGeneratesSingleLayer() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()

        // Single layer for all trails (avoids duplicate rendering)
        #expect(layers.count == 1)
        #expect(layers[0]["id"] as? String == LayerID.trails.identifier)
    }

    @Test("Combined filter uses OR logic for multiple activities")
    func combinedFilterUsesORLogic() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let filter = layers[0]["filter"] as? [Any]

        // Should start with "any" for OR logic
        #expect(filter?.first as? String == "any")
    }

    @Test("Single activity does not wrap in any")
    func singleActivityNoAnyWrapper() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let filter = layers[0]["filter"] as? [Any]

        // Single filter should use "all" directly (from hikingFilter)
        #expect(filter?.first as? String == "all")
    }

    @Test("Trail layer has correct style")
    func trailLayerHasCorrectStyle() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let trailLayer = layers[0]

        #expect(trailLayer["type"] as? String == "line")
        #expect(trailLayer["source"] as? String == SourceID.trails.identifier)
        #expect(trailLayer["source-layer"] as? String == provider.sourceLayer)
        #expect(trailLayer["minzoom"] as? Double == MapConfig.trailDisplayMinZoom)
    }

    @Test("No trails enabled produces no-match filter")
    func noTrailsEnabledProducesNoMatchFilter() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let filter = layers[0]["filter"] as? [Any]

        // Should produce a filter that matches nothing
        #expect(filter?.first as? String == "==")
    }

    @Test("Horse trails filter is included when enabled")
    func horseTrailsFilterIncluded() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let filter = layers[0]["filter"] as? [Any]

        // Single filter - should be the horse filter starting with "all"
        #expect(filter?.first as? String == "all")
    }

    @Test("Three activities combines with any")
    func threeActivitiesCombineWithAny() {
        let provider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = true
        config.horseTrailsEnabled = true
        let overlay = TrailsOverlay(provider: provider, configuration: config)

        let layers = overlay.layersJSON()
        let filter = layers[0]["filter"] as? [Any]

        // Should start with "any" and have 4 elements (any + 3 filters)
        #expect(filter?.first as? String == "any")
        #expect(filter?.count == 4)
    }
}
