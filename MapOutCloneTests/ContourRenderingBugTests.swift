// MapOutCloneTests/ContourRenderingBugTests.swift
import Foundation
import MapLibre
@testable import MapOutClone
import Testing

/// Integration tests to reproduce and verify the contour rendering bug.
///
/// BUG: 10m contour lines never appear at any zoom level.
/// EXPECTED: At zoom 12-14, blue 10m contour lines should be visible.
///
/// This test downloads contour tiles and verifies they render correctly.
@Suite("Contour Rendering Bug Tests")
struct ContourRenderingBugTests {
    // Test location: Mont Blanc area (known to have contour data)
    static let testCoordinate = CLLocationCoordinate2D(latitude: 45.8326, longitude: 6.8652)
    static let testZoom: Double = 13 // Zoom level where 10m contours should appear

    // MARK: - Style Load Tests

    /// Verify contour style loads without error.
    @Test("Contour style loads successfully")
    @MainActor
    func contourStyleLoadsSuccessfully() async throws {
        let mapView = try await createMapViewWithContourStyle()

        #expect(mapView.style != nil, "Style should load")

        // Verify contour source exists
        let source = mapView.style?.source(withIdentifier: SourceID.contours.identifier)
        #expect(source != nil, "Contour source should exist")
        #expect(source is MLNVectorTileSource, "Should be vector source")

        // Verify contour layers exist
        let contourLayer = mapView.style?.layer(withIdentifier: LayerID.contour.identifier)
        let indexLayer = mapView.style?.layer(withIdentifier: LayerID.contourIndex.identifier)
        #expect(contourLayer != nil, "Regular contour layer should exist")
        #expect(indexLayer != nil, "Index contour layer should exist")
    }

    /// Verify contour layers are line style layers.
    @Test("Contour layers are MLNLineStyleLayer")
    @MainActor
    func contourLayersAreLineStyleLayers() async throws {
        let mapView = try await createMapViewWithContourStyle()

        guard let style = mapView.style else {
            Issue.record("Style not loaded")
            return
        }

        let contourLayer = style.layer(withIdentifier: LayerID.contour.identifier)
        let indexLayer = style.layer(withIdentifier: LayerID.contourIndex.identifier)

        #expect(contourLayer is MLNLineStyleLayer, "Contour layer should be line layer")
        #expect(indexLayer is MLNLineStyleLayer, "Index layer should be line layer")
    }

    /// Verify contour layers don't have zoom limits that would prevent overzooming.
    @Test("Contour layers allow overzooming (no maxzoom)")
    @MainActor
    func contourLayersAllowOverzooming() async throws {
        let mapView = try await createMapViewWithContourStyle()

        guard let style = mapView.style else {
            Issue.record("Style not loaded")
            return
        }

        // Check that layers don't have restrictive zoom limits
        if let contourLayer = style.layer(withIdentifier: LayerID.contour.identifier) as? MLNLineStyleLayer {
            // maximumZoomLevel of 0 or very high means no restriction
            let maxZoom = contourLayer.maximumZoomLevel
            #expect(
                maxZoom == 0 || maxZoom >= 22,
                "Contour layer maxZoom (\(maxZoom)) should not block overzooming"
            )
        }
    }

    // MARK: - Rendering Verification Tests

    /// BUG REPRODUCTION: Query for visible contour features at zoom 13.
    ///
    /// This test attempts to render contours and query for visible features.
    /// If contours are not rendering, visibleFeatures will return empty.
    ///
    /// NOTE: This test requires network access to fetch tiles. It may be flaky
    /// in CI environments without network.
    @Test("Visible contour features at zoom 13")
    @MainActor
    func visibleContourFeaturesAtZoom13() async throws {
        let mapView = try await createMapViewWithContourStyle()

        guard let style = mapView.style else {
            Issue.record("Style not loaded")
            return
        }

        // Set map to test location at zoom 13 (where 10m contours exist)
        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)

        // Wait for tiles to load
        try await Task.sleep(for: .seconds(3))

        // Query for visible features in contour layers
        let contourLayerIDs: Set<String> = [
            LayerID.contour.identifier,
            LayerID.contourIndex.identifier,
        ]

        let visibleFeatures = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: contourLayerIDs
        )

        // Log what we found for debugging
        print("🗻 CONTOUR RENDERING TEST:")
        print("🗻 - Map center: \(mapView.centerCoordinate)")
        print("🗻 - Zoom level: \(mapView.zoomLevel)")
        print("🗻 - Visible features count: \(visibleFeatures.count)")

        if visibleFeatures.isEmpty {
            print("🗻 ❌ NO CONTOUR FEATURES VISIBLE - BUG REPRODUCED!")

            // Check if layers exist
            let hasContourLayer = style.layer(withIdentifier: LayerID.contour.identifier) != nil
            let hasIndexLayer = style.layer(withIdentifier: LayerID.contourIndex.identifier) != nil
            print("🗻 - Contour layer exists: \(hasContourLayer)")
            print("🗻 - Index layer exists: \(hasIndexLayer)")

            // Check source
            if let source = style.source(withIdentifier: SourceID.contours.identifier) as? MLNVectorTileSource {
                print("🗻 - Source URL: \(source.configurationURL?.absoluteString ?? "nil")")
            }
        } else {
            print("🗻 ✅ Found \(visibleFeatures.count) contour features")

            // Log some feature details
            for (index, feature) in visibleFeatures.prefix(5).enumerated() {
                let height = feature.attribute(forKey: "height") ?? "?"
                let nthLine = feature.attribute(forKey: "nth_line") ?? "?"
                print("🗻   Feature \(index): height=\(height), nth_line=\(nthLine)")
            }
        }

        // BUG REPRODUCTION: This expectation will FAIL if contours aren't rendering
        #expect(
            !visibleFeatures.isEmpty,
            "Should have visible contour features at zoom 13 - BUG: contours not rendering!"
        )
    }

    /// Test that verifies 10m contours specifically (nth_line 0, 1, 2).
    @Test("10m contours should be visible (nth_line 0, 1, 2)")
    @MainActor
    func tenMeterContoursVisible() async throws {
        let mapView = try await createMapViewWithContourStyle()

        guard mapView.style != nil else {
            Issue.record("Style not loaded")
            return
        }

        // Set map to test location at zoom 13
        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)

        // Wait for tiles to load
        try await Task.sleep(for: .seconds(3))

        // Query for features in the regular contour layer (not index layer)
        let regularContourLayerIDs: Set<String> = [LayerID.contour.identifier]

        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: regularContourLayerIDs
        )

        print("🗻 10M CONTOUR TEST:")
        print("🗻 - Regular contour features: \(features.count)")

        // Check if any features have nth_line values for 10m contours (0, 1, 2)
        let tenMeterContours = features.filter { feature in
            guard let nthLine = feature.attribute(forKey: "nth_line") as? Int else {
                return false
            }
            return nthLine == 0 || nthLine == 1 || nthLine == 2
        }

        print("🗻 - 10m contours (nth_line 0,1,2): \(tenMeterContours.count)")

        if tenMeterContours.isEmpty, !features.isEmpty {
            print("🗻 ⚠️ Have contour features but no 10m contours - filter issue?")
            // Log what nth_line values we DO have
            let nthLineValues = features.compactMap { $0.attribute(forKey: "nth_line") as? Int }
            let uniqueValues = Set(nthLineValues)
            print("🗻 - nth_line values found: \(uniqueValues.sorted())")
        }

        // BUG REPRODUCTION: This will FAIL if 10m contours aren't visible
        #expect(!features.isEmpty, "Should have contour features visible at zoom 13")
        #expect(
            !tenMeterContours.isEmpty,
            "Should have 10m contours (nth_line 0,1,2) visible - BUG: not rendering!"
        )
    }

    // MARK: - Filter Verification Tests

    /// Verify the contour layer filter syntax in the loaded style.
    @Test("Contour layer has correct filter")
    @MainActor
    func contourLayerHasCorrectFilter() async throws {
        let mapView = try await createMapViewWithContourStyle()

        guard let style = mapView.style,
              let layer = style.layer(withIdentifier: LayerID.contour.identifier) as? MLNLineStyleLayer
        else {
            Issue.record("Contour layer not found")
            return
        }

        // MapLibre converts JSON filters to NSPredicate
        // If predicate is nil, the filter might not have been parsed correctly
        let hasPredicate = layer.predicate != nil

        print("🗻 FILTER TEST:")
        print("🗻 - Layer has predicate: \(hasPredicate)")
        if let predicate = layer.predicate {
            print("🗻 - Predicate: \(predicate)")
        }

        #expect(hasPredicate, "Contour layer should have a filter (predicate)")
    }

    // MARK: - Helpers

    /// Creates a map view with contour style loaded.
    @MainActor
    private func createMapViewWithContourStyle() async throws -> MLNMapView {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)

        let style: [String: Any] = [
            "version": 8,
            "name": "Test Contour Style",
            "sources": [
                SourceID.contours.identifier: [
                    "type": "vector",
                    "url": provider.tileJSONURL,
                    "minzoom": provider.minZoom,
                    "maxzoom": provider.maxZoom,
                ],
            ],
            "layers": overlay.layersJSON(),
        ]

        let data = try JSONSerialization.data(withJSONObject: style, options: .prettyPrinted)
        guard let json = String(data: data, encoding: .utf8) else {
            throw TestError.jsonEncodingFailed
        }

        // Write to temp file
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_contour_style_\(UUID().uuidString).json")
        try json.write(to: tempURL, atomically: true, encoding: .utf8)

        // Create map view
        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500))
        mapView.styleURL = tempURL

        // Wait for style to load
        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 10 {
            try await Task.sleep(for: .milliseconds(100))
        }

        // Clean up temp file (MapLibre has already read it)
        try? FileManager.default.removeItem(at: tempURL)

        guard mapView.style != nil else {
            throw TestError.styleLoadTimeout
        }

        return mapView
    }

    enum TestError: Error {
        case jsonEncodingFailed
        case styleLoadTimeout
    }
}
