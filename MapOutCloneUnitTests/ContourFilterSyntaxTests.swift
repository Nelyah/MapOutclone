// MapOutCloneUnitTests/ContourFilterSyntaxTests.swift
import Foundation
import Testing

/// Tests to verify contour filter syntax matches MapTiler's official terrain style.
///
/// CONTEXT: MapTiler's official terrain style uses legacy filter syntax like:
///   ["!in", "nth_line", 10, 5]
///
/// MapLibre GL Native may have compatibility issues with expression-based filters.
/// These tests ensure we use the legacy syntax that is proven to work.
///
/// Reference: https://github.com/openmaptiles/maptiler-terrain-gl-style/blob/master/style.json
@Suite("Contour Filter Syntax Tests")
struct ContourFilterSyntaxTests {
    /// Regular contour filter should use legacy syntax matching MapTiler.
    ///
    /// MapTiler uses: ["!in", "nth_line", 10, 5]
    /// This is more compatible with MapLibre GL Native than expression syntax.
    @Test("Regular contour filter uses legacy syntax")
    func regularContourFilterUsesLegacySyntax() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Regular contour layer not found")
            return
        }

        guard let filter = contourLayer["filter"] as? [Any] else {
            Issue.record("Filter not found")
            return
        }

        // The filter should contain ["!in", "nth_line", 10, 5] somewhere
        // This is the legacy syntax that MapTiler uses
        let filterJSON = try? JSONSerialization.data(withJSONObject: filter)
        let filterString = filterJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        // Check for legacy syntax indicators
        let hasLegacyNotIn = filterString.contains("\"!in\"")

        // Check for expression syntax indicators (should NOT have these)
        let hasExpressionNot = filterString.contains("[\"!\",")
        let hasExpressionIn = filterString.contains("[\"in\",")
        let hasExpressionGet = filterString.contains("[\"get\"")
        let hasExpressionLiteral = filterString.contains("[\"literal\"")

        #expect(
            hasLegacyNotIn,
            """
            Regular contour filter should use legacy syntax ["!in", "nth_line", 10, 5]
            to match MapTiler's official terrain style.
            Current filter: \(filterString)
            """
        )

        #expect(
            !hasExpressionNot && !hasExpressionIn && !hasExpressionGet && !hasExpressionLiteral,
            """
            Filter should NOT use expression syntax (["!", ["in", ["get"...]])
            as this may not work correctly in MapLibre GL Native.
            Current filter: \(filterString)
            """
        )
    }

    /// Index contour filter should use legacy syntax matching MapTiler.
    ///
    /// MapTiler uses: ["in", "nth_line", 10, 5]
    @Test("Index contour filter uses legacy syntax")
    func indexContourFilterUsesLegacySyntax() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let indexLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourIndex.identifier
        }) else {
            Issue.record("Index contour layer not found")
            return
        }

        guard let filter = indexLayer["filter"] as? [Any] else {
            Issue.record("Filter not found")
            return
        }

        let filterJSON = try? JSONSerialization.data(withJSONObject: filter)
        let filterString = filterJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        // Check for legacy syntax - ["in", "nth_line", 10, 5] without the "!"
        // and NOT expression syntax
        let hasExpressionGet = filterString.contains("[\"get\"")
        let hasExpressionLiteral = filterString.contains("[\"literal\"")

        #expect(
            !hasExpressionGet && !hasExpressionLiteral,
            """
            Filter should NOT use expression syntax (["in", ["get"...]])
            as this may not work correctly in MapLibre GL Native.
            Current filter: \(filterString)
            """
        )
    }

    /// Elevation filter should use legacy comparison syntax.
    ///
    /// MapTiler style uses: [">", "height", 0]
    /// Not: [">", ["get", "height"], 0]
    @Test("Elevation filter uses legacy comparison syntax")
    func elevationFilterUsesLegacySyntax() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Regular contour layer not found")
            return
        }

        guard let filter = contourLayer["filter"] as? [Any] else {
            Issue.record("Filter not found")
            return
        }

        let filterJSON = try? JSONSerialization.data(withJSONObject: filter)
        let filterString = filterJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        // The elevation filter should be [">", "height", 0], not [">", ["get", "height"], 0]
        let hasLegacyComparison = filterString.contains("\">\",\"height\"")
        let hasExpressionGet = filterString.contains("[\"get\",\"height\"]")

        #expect(
            hasLegacyComparison || !hasExpressionGet,
            """
            Elevation filter should use legacy syntax [">", "height", 0]
            not expression syntax [">", ["get", "height"], 0]
            Current filter: \(filterString)
            """
        )
    }
}
