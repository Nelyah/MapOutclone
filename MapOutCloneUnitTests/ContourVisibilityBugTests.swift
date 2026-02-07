// MapOutCloneUnitTests/ContourVisibilityBugTests.swift
import Foundation
import Testing

@Suite("Contour Visibility Bug Tests")
struct ContourVisibilityBugTests {
    /// BUG: Contours disappear past zoom 14 because layers have maxzoom=14.
    /// Layers should NOT have maxzoom set, allowing MapLibre to overzoom.
    /// The source maxzoom (14) controls data availability, not rendering cutoff.
    @Test("Contour layers should not have maxzoom set (allows overzooming)")
    func contourLayersShouldNotHaveMaxZoom() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        for layer in layers {
            guard let layerId = layer["id"] as? String else { continue }

            // BUG: Currently layers have maxzoom: 14, which prevents rendering past zoom 14
            // FIX: Layers should NOT have maxzoom - only the source should have it
            let hasMaxZoom = layer["maxzoom"] != nil
            let message = "Layer '\(layerId)' should NOT have maxzoom. " +
                "Source maxzoom controls data, layer maxzoom blocks rendering."
            #expect(!hasMaxZoom, Comment(rawValue: message))
        }
    }

    /// Contour lines should only appear at high zoom levels to avoid clutter at coarse zooms.
    ///
    /// Root cause addressed: without layer-level minzoom, contours are visible at all zooms
    /// where source data exists, causing unexpected always-on rendering.
    @Test("Contour layers enforce high-zoom visibility thresholds")
    func contourLayersUseExpectedMinZoomThresholds() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Contour layer not found")
            return
        }

        guard let labelLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourLabel.identifier
        }) else {
            Issue.record("Contour label layer not found")
            return
        }

        #expect(contourLayer["minzoom"] as? Int == MapConfig.contourLineDisplayMinZoom)
        #expect(labelLayer["minzoom"] as? Int == MapConfig.contourLabelDisplayMinZoom)

        // Index layer disabled (nth_line property doesn't exist in Thunderforest tiles)
    }

    /// Verify the contour layer uses data-driven styling instead of filters.
    /// This approach shows all contour lines with different styles for 50m intervals.
    ///
    /// Note: Thunderforest tiles don't have nth_line property, so we use modulo on height.
    @Test("Regular contour layer uses data-driven styling without filters")
    func regularContourUsesDataDrivenStyling() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Regular contour layer not found")
            return
        }

        // Should NOT have a filter (we want all contours to render)
        let hasFilter = contourLayer["filter"] != nil
        #expect(
            !hasFilter,
            """
            Contour layer should not use filters. All contours should render with
            data-driven styling controlling line width and label visibility.
            """
        )

        // Should have data-driven line-width in paint
        guard let paint = contourLayer["paint"] as? [String: Any],
              let lineWidth = paint["line-width"]
        else {
            Issue.record("line-width not found in paint properties")
            return
        }

        // Verify line-width uses modulo expression
        let paintJSON = try? JSONSerialization.data(withJSONObject: lineWidth)
        let paintString = paintJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        let hasModulo = paintString.contains("\"%\"")
        #expect(hasModulo, "line-width should use modulo expression for 50m intervals")
    }
}
