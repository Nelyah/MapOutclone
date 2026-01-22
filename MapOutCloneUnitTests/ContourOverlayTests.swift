// MapOutCloneUnitTests/ContourOverlayTests.swift
import Foundation
import Testing

@Suite("ContourOverlay Tests")
struct ContourOverlayTests {
    @Test("ContourOverlay has correct identifiers")
    func contourOverlayHasCorrectIdentifiers() {
        let provider = MapTilerContourProvider()
        let overlay = ContourOverlay(provider: provider)

        #expect(overlay.overlayID == "contours")
        #expect(overlay.sourceID == SourceID.contours)
        #expect(overlay.layerIDs == [.contour, .contourIndex, .contourLabel])
        // JSON approach works when using correct fonts (Noto Sans from style's glyphs)
        #expect(overlay.requiresProgrammaticSource == false)
    }

    @Test("ContourOverlay generates valid source JSON")
    func contourOverlayGeneratesValidSourceJSON() {
        let provider = MapTilerContourProvider()
        let overlay = ContourOverlay(provider: provider)

        let json = overlay.sourceJSON()

        #expect(json != nil)
        #expect(json?["type"] as? String == "vector")
        #expect(json?["url"] as? String == provider.tileJSONURL)
    }

    @Test("ContourOverlay generates three layers")
    func contourOverlayGeneratesThreeLayers() {
        let provider = MapTilerContourProvider()
        let overlay = ContourOverlay(provider: provider)

        let layers = overlay.layersJSON()

        #expect(layers.count == 3)
        let layerIDs = layers.compactMap { $0["id"] as? String }
        #expect(layerIDs.contains(LayerID.contour.identifier))
        #expect(layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(layerIDs.contains(LayerID.contourLabel.identifier))
    }
}
