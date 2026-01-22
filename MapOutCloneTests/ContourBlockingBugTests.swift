// MapOutCloneTests/ContourBlockingBugTests.swift
import Foundation
import MapLibre
@testable import MapOutClone
import Testing

/// Tests verifying the contour blocking bug is FIXED.
///
/// ROOT CAUSE (fixed): OfflineNetworkBlocker was blocking contour .pbf tile requests
/// when isBlockingEnabled=true, causing MapLibre to receive empty responses.
///
/// FIX: Contour tiles are now allowed through the blocker, so they can be:
/// - Served from cache if previously downloaded
/// - Fetched from network if not cached
@Suite("Contour Blocking Bug Tests")
struct ContourBlockingBugTests {
    // Test location: Mont Blanc area (known to have contour data)
    static let testCoordinate = CLLocationCoordinate2D(latitude: 45.8326, longitude: 6.8652)
    static let testZoom: Double = 13

    // MARK: - Fix Verification Tests

    /// Verifies contours render when blocking is DISABLED (baseline test).
    @Test("Contours render when blocking is DISABLED")
    @MainActor
    func contoursRenderWhenBlockingDisabled() async throws {
        // Ensure blocking is DISABLED (download mode)
        OfflineNetworkBlocker.shared.isBlockingEnabled = false
        defer { OfflineNetworkBlocker.shared.isBlockingEnabled = true } // Reset

        let mapView = try await createMapViewWithContourStyle()

        guard mapView.style != nil else {
            Issue.record("Style not loaded")
            return
        }

        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)

        // Wait for tiles to load
        try await Task.sleep(for: .seconds(5))

        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🗻 BLOCKING DISABLED TEST:")
        print("🗻 - Blocking enabled: \(OfflineNetworkBlocker.shared.isBlockingEnabled)")
        print("🗻 - Visible features: \(features.count)")

        #expect(!features.isEmpty, "Contours SHOULD render when blocking is disabled")
    }

    /// FIX VERIFICATION: Contours should render even with blocker configured.
    ///
    /// After the fix, contour tiles are allowed through even when isBlockingEnabled=true,
    /// so users can see contours regardless of blocking state.
    @Test("Contours render with blocker active (fix verification)")
    @MainActor
    func contoursRenderWithBlockerActive() async throws {
        // Configure the blocker as the app does
        OfflineNetworkBlocker.configure()

        // Blocking is enabled (the default in the app)
        OfflineNetworkBlocker.shared.isBlockingEnabled = true

        let mapView = try await createMapViewWithContourStyle()

        guard mapView.style != nil else {
            Issue.record("Style not loaded")
            return
        }

        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)

        // Wait for tile loading
        try await Task.sleep(for: .seconds(5))

        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("🗻 FIX VERIFICATION TEST:")
        print("🗻 - Blocking enabled: \(OfflineNetworkBlocker.shared.isBlockingEnabled)")
        print("🗻 - Visible features: \(features.count)")

        // Contours should render even with blocking enabled
        // because contour tiles are allowed through the blocker
        #expect(
            !features.isEmpty,
            """
            Contours should render even with blocking enabled.
            The blocker allows contour tiles through.
            Found \(features.count) features, expected > 0.
            """
        )
    }

    // MARK: - Helpers

    @MainActor
    private func createMapViewWithContourStyle() async throws -> MLNMapView {
        let provider = MapTilerContourProvider()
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

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_blocking_\(UUID().uuidString).json")
        try json.write(to: tempURL, atomically: true, encoding: .utf8)

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500))
        mapView.styleURL = tempURL

        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 10 {
            try await Task.sleep(for: .milliseconds(100))
        }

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
