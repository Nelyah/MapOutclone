// MapOutCloneUnitTests/OverlayRegistryTests.swift
import Foundation
import Testing

@Suite("OverlayRegistry Tests")
struct OverlayRegistryTests {
    @Test("allOverlays returns contour and hillshade overlays")
    func allOverlaysReturnsContourAndHillshade() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.allOverlays(contourProvider: provider)

        let ids = overlays.map(\.overlayID)
        #expect(ids.contains("contours"))
        #expect(ids.contains("hillshade"))
        #expect(ids.count == 2)
    }

    @Test("jsonOverlays returns contour overlay (has JSON)")
    func jsonOverlaysReturnsContour() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.jsonOverlays(contourProvider: provider)

        // Contours should be included (has JSON source and layers)
        #expect(overlays.contains { $0.overlayID == "contours" })
    }

    @Test("programmaticOverlays returns hillshade only")
    func programmaticOverlaysReturnsHillshade() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.programmaticOverlays(contourProvider: provider)

        // ContourOverlay works via JSON (requiresProgrammaticSource = false)
        // HillshadeOverlay requires programmatic application (MLNRasterDEMSource)
        let ids = overlays.map(\.overlayID)
        #expect(ids == ["hillshade"])
    }
}
