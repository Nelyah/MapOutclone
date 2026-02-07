// MapOutCloneUnitTests/ContourFilterSyntaxTests.swift
import Foundation
import Testing

/// Tests for contour styling approach using data-driven paint properties.
///
/// CONTEXT: MapLibre Native iOS filters do NOT support the `%` modulo operator.
/// We use data-driven styling with expressions in paint properties instead.
///
/// This approach:
/// - Shows all contour features (no filter blocking)
/// - Uses expressions in paint context (where modulo IS supported)
/// - Makes 50m lines bold via line-width expression
/// - Shows labels only on 50m lines via text-opacity expression
///
/// Reference: MapLibre Style Spec v8 expression support
@Suite("Contour Filter Syntax Tests")
struct ContourFilterSyntaxTests {
    /// Regular contour layer should use data-driven line-width for 50m bold lines.
    @Test("Regular contour layer uses data-driven line-width")
    func regularContourUsesDataDrivenLineWidth() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let contourLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contour.identifier
        }) else {
            Issue.record("Regular contour layer not found")
            return
        }

        // Should NOT have a filter (we want all contours to show)
        let hasFilter = contourLayer["filter"] != nil
        #expect(
            !hasFilter,
            "Contour layer should not use filters (all contours should render)"
        )

        // Should have data-driven line-width in paint
        guard let paint = contourLayer["paint"] as? [String: Any] else {
            Issue.record("Paint properties not found")
            return
        }

        guard let lineWidth = paint["line-width"] else {
            Issue.record("line-width not found in paint properties")
            return
        }

        let paintJSON = try? JSONSerialization.data(withJSONObject: lineWidth)
        let paintString = paintJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        // Check for modulo expression in line-width
        let hasModulo = paintString.contains("\"%\"")
        let hasCase = paintString.contains("\"case\"")

        #expect(
            hasModulo && hasCase,
            """
            line-width should use modulo expression for 50m intervals.
            Current line-width: \(paintString)
            """
        )
    }

    /// Index contour layer should be disabled (minzoom: 99).
    @Test("Index contour layer is disabled")
    func indexContourLayerIsDisabled() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let indexLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourIndex.identifier
        }) else {
            Issue.record("Index contour layer not found")
            return
        }

        guard let minzoom = indexLayer["minzoom"] as? Int else {
            Issue.record("minzoom not found")
            return
        }

        #expect(
            minzoom >= 99,
            """
            Index layer should be disabled (minzoom >= 99).
            Current minzoom: \(minzoom)
            """
        )
    }

    /// Label layer should use data-driven text-opacity for 50m intervals only.
    @Test("Label layer uses data-driven text-opacity")
    func labelLayerUsesDataDrivenTextOpacity() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        let layers = overlay.layersJSON()

        guard let labelLayer = layers.first(where: {
            ($0["id"] as? String) == LayerID.contourLabel.identifier
        }) else {
            Issue.record("Label layer not found")
            return
        }

        // Should have data-driven text-opacity in paint
        guard let paint = labelLayer["paint"] as? [String: Any] else {
            Issue.record("Paint properties not found")
            return
        }

        guard let textOpacity = paint["text-opacity"] else {
            Issue.record("text-opacity not found in paint properties")
            return
        }

        let paintJSON = try? JSONSerialization.data(withJSONObject: textOpacity)
        let paintString = paintJSON.flatMap { String(data: $0, encoding: .utf8) } ?? ""

        // Check for modulo expression in text-opacity
        let hasModulo = paintString.contains("\"%\"")
        let hasCase = paintString.contains("\"case\"")

        #expect(
            hasModulo && hasCase,
            """
            text-opacity should use modulo expression for 50m intervals.
            Current text-opacity: \(paintString)
            """
        )
    }
}
