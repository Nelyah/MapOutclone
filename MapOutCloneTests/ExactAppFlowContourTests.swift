// MapOutCloneTests/ExactAppFlowContourTests.swift
import CoreLocation
import Foundation
import MapLibre
@testable import MapOutClone
import Testing

/// Tests that use the EXACT same code path as the app.
///
/// If these tests pass but the app fails, there's a difference we haven't found.
/// If these tests fail, we've successfully reproduced the bug.
@Suite("Exact App Flow Contour Tests", .serialized)
struct ExactAppFlowContourTests {
    // Test location: Mont Blanc area (known to have contour data)
    static let testCoordinate = CLLocationCoordinate2D(latitude: 45.8326, longitude: 6.8652)
    static let testZoom: Double = 13

    /// Test using the EXACT app initialization flow.
    ///
    /// This test replicates:
    /// 1. OfflineNetworkBlocker.configure() - called in MapOutCloneApp.init()
    /// 2. DIContainer.shared - used by the app
    /// 3. MapStyleManager.prepareInitialStyle() - called in ContentView.body task
    /// 4. styleManager.currentRenderStyleURL - used by MapView
    /// 5. MLNMapView with that style URL
    @Test("Contours render using exact app code path")
    @MainActor
    func contoursRenderUsingExactAppCodePath() async throws {
        // 1. Configure OfflineNetworkBlocker EXACTLY like MapOutCloneApp.init() does
        OfflineNetworkBlocker.configure()
        print("🧪 TEST: OfflineNetworkBlocker configured")

        // 2. Get the EXACT same container the app uses
        let container = DIContainer.shared
        let styleManager = container.styleManager
        print("🧪 TEST: Got DIContainer.shared.styleManager")

        // 3. Prepare initial style EXACTLY like ContentView does
        await styleManager.prepareInitialStyle()
        print("🧪 TEST: prepareInitialStyle() complete, isReady=\(styleManager.isReady)")

        // 4. Get the style URL EXACTLY like MapView does
        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL")
            return
        }
        print("🧪 TEST: Got styleURL: \(styleURL.absoluteString.prefix(100))...")

        // 5. Create MLNMapView EXACTLY like MapView.makeUIView does
        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500), styleURL: styleURL)
        print("🧪 TEST: Created MLNMapView with styleURL")

        // 6. Wait for style to load (like the app waits for didFinishLoading)
        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 15 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard let style = mapView.style else {
            Issue.record("Style failed to load within 15 seconds")
            return
        }
        print("🧪 TEST: Style loaded: \(style.name ?? "unnamed")")

        // 7. Log blocking status EXACTLY like MapView.Coordinator.didFinishLoading does
        print("🧪 TEST: Blocking status: \(OfflineNetworkBlocker.shared.isBlockingEnabled ? "BLOCKING" : "ALLOWING")")

        // 8. Verify contour layers exist in the style
        MapLayerConfigurator.verifyContourLayers(in: style)

        // 9. Set map position to test location
        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)
        print("🧪 TEST: Set center to Mont Blanc at zoom \(Self.testZoom)")

        // 10. Wait for tiles to load (longer wait for network)
        try await Task.sleep(for: .seconds(10))
        print("🧪 TEST: Waited 10 seconds for tiles")

        // 11. Query for visible features - THE ACTUAL TEST
        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🧪 TEST RESULT: Found \(features.count) contour features")

        if features.isEmpty {
            // Log more diagnostic info
            print("🧪 TEST: NO FEATURES - checking layer state...")
            if let layer = style.layer(withIdentifier: LayerID.contour.identifier) {
                print("🧪 TEST: Layer '\(LayerID.contour.identifier)' exists, isVisible=\(layer.isVisible)")
            } else {
                print("🧪 TEST: Layer '\(LayerID.contour.identifier)' NOT FOUND!")
            }

            // Check all contour layer IDs
            for layerID in [LayerID.contour, LayerID.contourIndex, LayerID.contourLabel] {
                let layerExists = style.layer(withIdentifier: layerID.identifier) != nil
                print("🧪 TEST: Layer '\(layerID.identifier)' exists: \(layerExists)")
            }

            // Check source
            let sourceExists = style.source(withIdentifier: SourceID.contours.identifier) != nil
            print("🧪 TEST: Source '\(SourceID.contours.identifier)' exists: \(sourceExists)")
        }

        // THE EXPECTATION: We should see contour features
        #expect(
            !features.isEmpty,
            """
            BUG REPRODUCED: No contour features visible using exact app code path.
            - OfflineNetworkBlocker.configure() was called
            - Used DIContainer.shared.styleManager
            - Used currentRenderStyleURL
            - Blocking enabled: \(OfflineNetworkBlocker.shared.isBlockingEnabled)
            """
        )
    }

    /// Test using RASTER style (terrain) which is simpler than vector.
    /// The terrain style uses raster tiles + contours overlay - no vector base map.
    @Test("Contours render with terrain (raster) style")
    @MainActor
    func contoursRenderWithTerrainStyle() async throws {
        // Disable blocking to allow network requests
        OfflineNetworkBlocker.shared.isBlockingEnabled = false
        defer { OfflineNetworkBlocker.shared.isBlockingEnabled = true }

        let container = DIContainer.shared
        let styleManager = container.styleManager

        // Switch to terrain style (raster-based)
        styleManager.setStyle(.terrain)
        print("🧪 TEST: Switched to terrain style")

        await styleManager.prepareInitialStyle()
        print("🧪 TEST: prepareInitialStyle complete")

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL for terrain style")
            return
        }
        print("🧪 TEST: Got styleURL: \(styleURL.absoluteString.prefix(100))...")

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500), styleURL: styleURL)

        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 15 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard let style = mapView.style else {
            Issue.record("Style failed to load")
            return
        }
        print("🧪 TEST: Style loaded: \(style.name ?? "unnamed")")

        // Verify contour layers exist
        let contourLayer = style.layer(withIdentifier: LayerID.contour.identifier)
        let indexLayer = style.layer(withIdentifier: LayerID.contourIndex.identifier)
        print("🧪 TEST: contour layer exists: \(contourLayer != nil)")
        print("🧪 TEST: contour_index layer exists: \(indexLayer != nil)")

        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)
        print("🧪 TEST: Set center to Mont Blanc at zoom \(Self.testZoom)")

        // Wait for tiles to load
        try await Task.sleep(for: .seconds(10))
        print("🧪 TEST: Waited 10 seconds for tiles")

        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🧪 TEST: Found \(features.count) contour features")

        #expect(!features.isEmpty, "Contours should render with terrain (raster) style")
    }

    /// Test using EXACT app startup location (Switzerland zoom 8) then zooming in.
    ///
    /// This test verifies:
    /// 1. App starts at Switzerland (46.8, 8.2) at zoom 8 - no contours expected (below minzoom 9)
    /// 2. User zooms to level 12 - contours SHOULD appear
    /// 3. If no contours at zoom 12 - BUG REPRODUCED
    @Test("Contours appear when zooming from app default location")
    @MainActor
    func contoursAppearWhenZoomingFromAppDefault() async throws {
        // 1. Configure EXACTLY like the app
        OfflineNetworkBlocker.configure()

        let container = DIContainer.shared
        let styleManager = container.styleManager

        // Reset to standard style (in case previous test changed it)
        styleManager.setStyle(.standard)

        await styleManager.prepareInitialStyle()

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL")
            return
        }

        // 2. Create map at EXACT app default location
        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500), styleURL: styleURL)

        // Wait for style to load
        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 15 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard let style = mapView.style else {
            Issue.record("Style failed to load")
            return
        }

        // 3. Apply post-load modifications EXACTLY like MapView.Coordinator.didFinishLoading
        MapLayerConfigurator.addBundledMBTilesLayers(to: style)
        HillshadeOverlay().applyAfterLoad(to: style)
        MapLayerConfigurator.verifyContourLayers(in: style)

        // 4. Start at default location (zoom 8 - no contours expected)
        mapView.setCenter(MapConfig.defaultCenter, zoomLevel: MapConfig.initialZoom, animated: false)
        print("🧪 TEST: Starting at app default: Switzerland zoom \(MapConfig.initialZoom)")

        try await Task.sleep(for: .seconds(2))

        // Verify no contours at zoom 8 (expected - below minzoom 9)
        let featuresAtZoom8 = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )
        print("🧪 TEST: Features at zoom 8: \(featuresAtZoom8.count) (expected: 0)")

        // 5. NOW ZOOM IN to level 12 where contours SHOULD appear
        let mountainLocation = CLLocationCoordinate2D(latitude: 46.55, longitude: 7.98) // Near Jungfrau
        mapView.setCenter(mountainLocation, zoomLevel: 12, animated: false)
        print("🧪 TEST: Zoomed to level 12 near Jungfrau")

        // 6. Wait for tiles to load
        try await Task.sleep(for: .seconds(10))

        // 7. Query for contour features - THE CRITICAL TEST
        let featuresAtZoom12 = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )
        print("🧪 TEST: Features at zoom 12: \(featuresAtZoom12.count)")

        // Log diagnostic info if no features
        if featuresAtZoom12.isEmpty {
            print("🧪 TEST: NO CONTOURS AT ZOOM 12 - checking state:")
            if let layer = style.layer(withIdentifier: LayerID.contour.identifier) as? MLNLineStyleLayer {
                print("🧪 TEST:   Layer visible: \(layer.isVisible)")
                print("🧪 TEST:   Min zoom: \(layer.minimumZoomLevel)")
                print("🧪 TEST:   Max zoom: \(layer.maximumZoomLevel)")
            }
            if let source = style.source(withIdentifier: SourceID.contours.identifier) {
                print("🧪 TEST:   Source exists: true, type: \(type(of: source))")
            }
            print("🧪 TEST:   Blocking enabled: \(OfflineNetworkBlocker.shared.isBlockingEnabled)")
        }

        // THE EXPECTATION: Contours MUST be visible at zoom 12
        #expect(
            !featuresAtZoom12.isEmpty,
            """
            BUG REPRODUCED: No contour features visible at zoom 12.
            - Started at app default (Switzerland zoom 8)
            - Zoomed to level 12 near Jungfrau
            - Expected contours but found none
            - Blocking enabled: \(OfflineNetworkBlocker.shared.isBlockingEnabled)
            """
        )
    }

    /// Test that dumps the actual style JSON to see what's being loaded.
    @Test("Dump style JSON for inspection")
    @MainActor
    func dumpStyleJSONForInspection() async throws {
        let container = DIContainer.shared
        let styleManager = container.styleManager

        await styleManager.prepareInitialStyle()

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL")
            return
        }

        print("🧪 STYLE URL: \(styleURL.absoluteString)")

        // Read the style file contents
        guard let styleData = try? Data(contentsOf: styleURL),
              let styleJSON = try? JSONSerialization.jsonObject(with: styleData) as? [String: Any]
        else {
            Issue.record("Could not read style file at \(styleURL)")
            return
        }

        // Check for contour source
        let sources = styleJSON["sources"] as? [String: Any] ?? [:]
        let hasContourSource = sources[SourceID.contours.identifier] != nil
        print("🧪 STYLE: Has contour source '\(SourceID.contours.identifier)': \(hasContourSource)")

        if let contourSource = sources[SourceID.contours.identifier] as? [String: Any] {
            print("🧪 STYLE: Contour source: \(contourSource)")
        }

        // Check for contour layers
        let layers = styleJSON["layers"] as? [[String: Any]] ?? []
        let contourLayers = layers.filter { layer in
            guard let id = layer["id"] as? String else { return false }
            return id.contains("contour")
        }
        print("🧪 STYLE: Found \(contourLayers.count) contour-related layers")

        for layer in contourLayers {
            let id = layer["id"] as? String ?? "?"
            let filter = layer["filter"]
            print("🧪 STYLE:   - \(id): filter=\(String(describing: filter))")
        }

        // CRITICAL: Verify contours are actually in the style
        #expect(hasContourSource, "Style must have contour source!")
        #expect(contourLayers.count >= 3, "Style must have at least 3 contour layers (contour, contour_index, contour_label)")
    }

    // MARK: - 10m Contour Line Bug Reproduction

    /// Test at app's DEFAULT state - Switzerland zoom 8.
    /// At zoom 8, NO contours should appear (contour minZoom is 9).
    /// This is EXPECTED behavior, not a bug.
    @Test("No contours at default zoom 8 (expected)")
    @MainActor
    func noContoursAtDefaultZoom() async throws {
        OfflineNetworkBlocker.configure()

        let container = DIContainer.shared
        let styleManager = container.styleManager

        await styleManager.prepareInitialStyle()

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL")
            return
        }

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500), styleURL: styleURL)

        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 15 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard mapView.style != nil else {
            Issue.record("Style failed to load")
            return
        }

        // Use DEFAULT app location - Switzerland at zoom 8
        mapView.setCenter(MapConfig.defaultCenter, zoomLevel: MapConfig.initialZoom, animated: false)
        print("🧪 DEFAULT TEST: At Switzerland zoom \(MapConfig.initialZoom)")

        try await Task.sleep(for: .seconds(5))

        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🧪 DEFAULT TEST: Found \(features.count) contours at zoom \(MapConfig.initialZoom)")

        // At zoom 8, we EXPECT no contours (minZoom is 9)
        // This test documents the expected behavior
        #expect(
            features.isEmpty,
            """
            At zoom \(MapConfig.initialZoom), contours should NOT appear.
            Contour minZoom is 9, so they only appear at zoom 9+.
            Found \(features.count) features unexpectedly.
            """
        )
    }

    /// BUG REPRODUCTION: 10m contour lines not appearing in the app.
    ///
    /// This test specifically targets the `contour` layer which shows 10m interval
    /// contour lines (non-index contours where nth_line is NOT 5 or 10).
    ///
    /// Using GRENOBLE location where user has downloaded tiles.
    /// Matches EXACT app timing: set center BEFORE style loads, modifications AFTER.
    ///
    /// If this test FAILS, we have reproduced the user's bug.
    /// If this test PASSES, something differs between test and app.
    @Test("10m contour lines appear at Grenoble zoom 13")
    @MainActor
    func tenMeterContourLinesAppear() async throws {
        // Grenoble area - where user has downloaded tiles
        let grenobleCoordinate = CLLocationCoordinate2D(latitude: 45.1885, longitude: 5.7245)

        // Use EXACT app initialization
        OfflineNetworkBlocker.configure()

        let container = DIContainer.shared
        let styleManager = container.styleManager

        await styleManager.prepareInitialStyle()

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Failed to get currentRenderStyleURL")
            return
        }

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500), styleURL: styleURL)

        // EXACTLY like app: set initial center BEFORE style finishes loading
        // App does this in makeUIView, THEN waits for didFinishLoading
        mapView.setCenter(grenobleCoordinate, zoomLevel: 13, animated: false)
        print("🧪 10M TEST: Set center to Grenoble at zoom 13 (before style load)")

        // Wait for style to load (like waiting for didFinishLoading delegate)
        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 15 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard let style = mapView.style else {
            Issue.record("Style failed to load within 15 seconds")
            return
        }

        // Apply post-load modifications EXACTLY like MapView.Coordinator.didFinishLoading
        MapLayerConfigurator.addBundledMBTilesLayers(to: style)
        HillshadeOverlay().applyAfterLoad(to: style)
        MapLayerConfigurator.verifyContourLayers(in: style)

        // Verify hillshade was added
        let hillshadeLayer = style.layer(withIdentifier: LayerID.hillshade.identifier)
        print("🧪 10M TEST: Hillshade layer exists: \(hillshadeLayer != nil)")

        // Log all layers to see the order
        print("🧪 10M TEST: Layer order (bottom to top):")
        for (index, layer) in style.layers.enumerated() {
            let isContour = layer.identifier.contains("contour")
            let isHillshade = layer.identifier == LayerID.hillshade.identifier
            if isContour || isHillshade {
                print("🧪 10M TEST:   [\(index)] \(layer.identifier) \(isContour ? "← CONTOUR" : "") \(isHillshade ? "← HILLSHADE" : "")")
            }
        }

        // Wait for tiles to load
        try await Task.sleep(for: .seconds(10))

        // Query SPECIFICALLY for the 'contour' layer (10m contours, not index)
        // This layer uses filter: ["!in", "nth_line", 10, 5] to show non-index contours
        let tenMeterFeatures = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🧪 10M TEST: Found \(tenMeterFeatures.count) features in '\(LayerID.contour.identifier)' layer")

        // Also check index contours for comparison
        let indexFeatures = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contourIndex.identifier]
        )
        print("🧪 10M TEST: Found \(indexFeatures.count) features in '\(LayerID.contourIndex.identifier)' layer")

        // Log layer state for diagnostics
        if tenMeterFeatures.isEmpty {
            print("🧪 10M TEST: NO 10m CONTOURS FOUND - checking layer state:")
            if let layer = style.layer(withIdentifier: LayerID.contour.identifier) as? MLNLineStyleLayer {
                print("🧪 10M TEST:   Layer exists: true")
                print("🧪 10M TEST:   isVisible: \(layer.isVisible)")
                print("🧪 10M TEST:   minZoom: \(layer.minimumZoomLevel)")
                print("🧪 10M TEST:   maxZoom: \(layer.maximumZoomLevel)")
            } else {
                print("🧪 10M TEST:   Layer '\(LayerID.contour.identifier)' NOT FOUND in style!")
            }

            if let source = style.source(withIdentifier: SourceID.contours.identifier) {
                print("🧪 10M TEST:   Source exists: true, type: \(type(of: source))")
            } else {
                print("🧪 10M TEST:   Source '\(SourceID.contours.identifier)' NOT FOUND!")
            }
        }

        // THE BUG: If this expectation FAILS, we've reproduced the user's bug
        #expect(
            !tenMeterFeatures.isEmpty,
            """
            BUG REPRODUCED: No 10m contour lines visible.
            - Location: Grenoble (45.19, 5.72) at zoom 13
            - Layer: '\(LayerID.contour.identifier)'
            - Index contours found: \(indexFeatures.count)
            - 10m contours found: \(tenMeterFeatures.count)

            This matches the user report: "10m contour lines not appearing"
            """
        )
    }
}
