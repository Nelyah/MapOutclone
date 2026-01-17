// MapOutCloneUnitTests/HillshadeOverlayTests.swift
import Foundation
import Testing

@Suite("HillshadeOverlay Tests")
struct HillshadeOverlayTests {
    @Test("HillshadeOverlay has correct identifiers")
    func hillshadeOverlayHasCorrectIdentifiers() {
        let overlay = HillshadeOverlay()

        #expect(overlay.overlayID == "hillshade")
        #expect(overlay.sourceID == SourceID.terrainDEM)
        #expect(overlay.layerIDs == [.hillshade])
        #expect(overlay.requiresProgrammaticSource == true)
    }

    @Test("HillshadeOverlay returns nil for sourceJSON")
    func hillshadeOverlayReturnsNilForSourceJSON() {
        let overlay = HillshadeOverlay()

        #expect(overlay.sourceJSON() == nil)
    }

    @Test("HillshadeOverlay returns empty layers")
    func hillshadeOverlayReturnsEmptyLayers() {
        let overlay = HillshadeOverlay()

        #expect(overlay.layersJSON().isEmpty)
    }
}
