// MapOutCloneUnitTests/OverlayRegistryTests.swift
import Foundation
import Testing

@Suite("OverlayRegistry Tests")
struct OverlayRegistryTests {
    @Test("allOverlays returns contour, hillshade, and trails overlays")
    func allOverlaysReturnsContourHillshadeAndTrails() {
        let provider = makeTestContourProvider()
        let overlays = OverlayRegistry.allOverlays(contourProvider: provider)

        let ids = overlays.map(\.overlayID)
        #expect(ids.contains("contours"))
        #expect(ids.contains("hillshade"))
        #expect(ids.contains("trails"))
        #expect(ids.count == 3)
    }

    @Test("jsonOverlays returns contour overlay (has JSON)")
    func jsonOverlaysReturnsContour() {
        let provider = makeTestContourProvider()
        let overlays = OverlayRegistry.jsonOverlays(contourProvider: provider)

        // Contours should be included (has JSON source and layers)
        #expect(overlays.contains { $0.overlayID == "contours" })
    }

    @Test("programmaticOverlays returns hillshade only")
    func programmaticOverlaysReturnsHillshade() {
        let provider = makeTestContourProvider()
        let overlays = OverlayRegistry.programmaticOverlays(contourProvider: provider)

        // ContourOverlay works via JSON (requiresProgrammaticSource = false)
        // HillshadeOverlay requires programmatic application (MLNRasterDEMSource)
        let ids = overlays.map(\.overlayID)
        #expect(ids == ["hillshade"])
    }

    @Test("Registry includes TrailsOverlay when trails enabled")
    func registryIncludesTrailsOverlay() {
        let contourProvider = makeTestContourProvider()
        let trailProvider = OpenFreeMapTrailProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true // Enable at least one trail type

        let overlays = OverlayRegistry.allOverlays(
            contourProvider: contourProvider,
            trailProvider: trailProvider,
            configuration: config
        )

        let trailsOverlay = overlays.first { $0.overlayID == "trails" }
        #expect(trailsOverlay != nil)
    }

    @Test("allOverlays returns three overlays when trails enabled")
    func allOverlaysReturnsThreeOverlays() {
        let contourProvider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let overlays = OverlayRegistry.allOverlays(
            contourProvider: contourProvider,
            configuration: config
        )

        let ids = overlays.map(\.overlayID)
        #expect(ids.contains("contours"))
        #expect(ids.contains("hillshade"))
        #expect(ids.contains("trails"))
        #expect(ids.count == 3)
    }

    @Test("jsonOverlays includes trails overlay")
    func jsonOverlaysIncludesTrails() {
        let contourProvider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.cyclingTrailsEnabled = true

        let overlays = OverlayRegistry.jsonOverlays(
            contourProvider: contourProvider,
            configuration: config
        )

        // Trails overlay contributes JSON source and layers
        #expect(overlays.contains { $0.overlayID == "trails" })
    }
}
