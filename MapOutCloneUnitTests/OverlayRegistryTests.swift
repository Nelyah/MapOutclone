// MapOutCloneUnitTests/OverlayRegistryTests.swift
import Foundation
import Testing

@Suite("OverlayRegistry Tests")
struct OverlayRegistryTests {
    @Test("allOverlays returns contour and hillshade")
    func allOverlaysReturnsContourAndHillshade() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.allOverlays(contourProvider: provider)

        let ids = overlays.map(\.overlayID)
        #expect(ids.contains("contours"))
        #expect(ids.contains("hillshade"))
    }

    @Test("jsonOverlays excludes programmatic-only overlays")
    func jsonOverlaysExcludesProgrammaticOnly() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.jsonOverlays(contourProvider: provider)

        // Contours should be included (has JSON)
        #expect(overlays.contains { $0.overlayID == "contours" })

        // Hillshade should be excluded (programmatic only)
        #expect(!overlays.contains { $0.overlayID == "hillshade" })
    }

    @Test("programmaticOverlays returns only programmatic overlays")
    func programmaticOverlaysReturnsOnlyProgrammatic() {
        let provider = MapTilerContourProvider()
        let overlays = OverlayRegistry.programmaticOverlays(contourProvider: provider)

        // Hillshade should be included
        #expect(overlays.contains { $0.overlayID == "hillshade" })

        // Contours should be excluded
        #expect(!overlays.contains { $0.overlayID == "contours" })
    }
}
