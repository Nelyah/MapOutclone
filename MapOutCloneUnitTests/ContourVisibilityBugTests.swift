// MapOutCloneUnitTests/ContourVisibilityBugTests.swift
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

        guard let indexLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourIndex.identifier
        }) else {
            Issue.record("Contour index layer not found")
            return
        }

        guard let labelLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourLabel.identifier
        }) else {
            Issue.record("Contour label layer not found")
            return
        }

        #expect(contourLayer["minzoom"] as? Int == MapConfig.contourLineDisplayMinZoom)
        #expect(indexLayer["minzoom"] as? Int == MapConfig.contourLineDisplayMinZoom)
        #expect(labelLayer["minzoom"] as? Int == MapConfig.contourLabelDisplayMinZoom)
    }

    /// Verify the regular contour filter correctly excludes only index contours (nth_line 5 and 10).
    /// This ensures 10m contours (nth_line 0, 1, 2) are included.
    ///
    /// Uses legacy filter syntax: ["!in", "nth_line", 10, 5]
    @Test("Regular contour filter excludes only index contour nth_line values")
    func regularContourFilterExcludesOnlyIndexValues() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Regular contour layer not found")
            return
        }

        guard let filter = contourLayer["filter"] as? [Any],
              filter.count == 3
        else {
            Issue.record("Filter should have 3 elements: [all, elevation_filter, nth_line_filter]")
            return
        }

        // Verify it's an "all" compound filter
        #expect(filter[0] as? String == "all", "Filter should use 'all' operator")

        // Verify the nth_line filter uses legacy syntax: ["!in", "nth_line", 10, 5]
        guard let nthLineFilter = filter[2] as? [Any],
              nthLineFilter.count == 4,
              nthLineFilter[0] as? String == "!in",
              nthLineFilter[1] as? String == "nth_line"
        else {
            Issue.record("nth_line filter should be ['!in', 'nth_line', 10, 5] (legacy syntax)")
            return
        }

        // Extract the excluded values (elements 2 and 3)
        let excludedValues = [nthLineFilter[2], nthLineFilter[3]].compactMap { $0 as? Int }

        let message = "Filter should exclude nth_line 5 and 10 (index contours), allowing 0, 1, 2 (10m contours)"
        #expect(Set(excludedValues) == Set([10, 5]), Comment(rawValue: message))
    }
}
