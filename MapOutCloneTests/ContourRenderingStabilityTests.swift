// MapOutCloneTests/ContourRenderingStabilityTests.swift
import MapLibre
@testable import MapOutClone
import Testing

/// Tests verifying that contour style setup is stable after race condition fixes.
///
/// These tests run multiple iterations to catch any remaining flakiness in:
/// - MapStyleManager initialization
/// - Style URL generation
/// - Contour layer/source setup
///
/// Note: Tests verify style structure, not actual tile rendering (which requires network).
@Suite("Contour Rendering Stability Tests")
struct ContourRenderingStabilityTests {
    // Grenoble coordinates (problematic location from the bug report)
    static let grenobleCoordinate = CLLocationCoordinate2D(latitude: 45.1885, longitude: 5.7245)

    /// After fixing race conditions, contour style setup should be stable.
    /// This test runs multiple iterations to catch any remaining flakiness
    /// in MapStyleManager and style loading.
    @Test("Contour style setup is consistent across multiple map loads")
    func contourStyleSetupIsConsistent() async throws {
        let iterations = 5
        var successCount = 0

        for iteration in 1 ... iterations {
            let result = try await createAndVerifyContourStyle()
            if result.hasAllContourComponents {
                successCount += 1
            } else {
                Issue.record("Iteration \(iteration): \(result.errorDescription)")
            }
        }

        // All iterations should succeed (no flakiness after race condition fixes)
        #expect(
            successCount == iterations,
            "Expected \(iterations) successful iterations, got \(successCount). Flakiness detected."
        )
    }

    /// Creates a MapStyleManager and verifies contour components are present.
    private func createAndVerifyContourStyle() async throws -> ContourVerificationResult {
        let styleManager = await MapStyleManager()
        await styleManager.prepareInitialStyle()

        guard let styleURL = await styleManager.currentRenderStyleURL else {
            return ContourVerificationResult(errorDescription: "No style URL generated")
        }

        let mapView = await MainActor.run {
            let view = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
            view.styleURL = styleURL
            view.setCenter(Self.grenobleCoordinate, zoomLevel: 13, animated: false)
            return view
        }

        // Wait for style to load
        let styleLoaded = try await waitForStyleLoad(mapView: mapView, timeout: 10)
        guard styleLoaded else {
            return ContourVerificationResult(errorDescription: "Style failed to load within timeout")
        }

        return await MainActor.run { verifyContourComponents(in: mapView) }
    }

    /// Waits for the map style to load with a timeout.
    private func waitForStyleLoad(mapView: MLNMapView, timeout: TimeInterval) async throws -> Bool {
        let startTime = Date()
        while Date().timeIntervalSince(startTime) < timeout {
            let hasStyle = await MainActor.run { mapView.style != nil }
            if hasStyle { return true }
            try await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    /// Verifies contour layers and source are present in the map style.
    @MainActor
    private func verifyContourComponents(in mapView: MLNMapView) -> ContourVerificationResult {
        guard let style = mapView.style else {
            return ContourVerificationResult(errorDescription: "No style loaded")
        }
        let hasLayer = style.layer(withIdentifier: LayerID.contour.identifier) != nil
        let hasIndexLayer = style.layer(withIdentifier: LayerID.contourIndex.identifier) != nil
        let hasSource = style.source(withIdentifier: SourceID.contours.identifier) != nil

        if hasLayer, hasIndexLayer, hasSource {
            return ContourVerificationResult(hasAllContourComponents: true)
        }
        return ContourVerificationResult(
            errorDescription: "layer=\(hasLayer), indexLayer=\(hasIndexLayer), source=\(hasSource)"
        )
    }

    /// Result of contour verification check.
    private struct ContourVerificationResult {
        var hasAllContourComponents: Bool = false
        var errorDescription: String = ""
    }

    /// Verify MapStyleManager.isReady becomes true consistently after prepareInitialStyle.
    @Test("MapStyleManager.isReady is set consistently")
    func mapStyleManagerIsReadyConsistently() async throws {
        let iterations = 5
        var readyCount = 0

        for _ in 1 ... iterations {
            let styleManager = await MapStyleManager()
            await styleManager.prepareInitialStyle()

            let isReady = await styleManager.isReady
            if isReady {
                readyCount += 1
            }
        }

        #expect(
            readyCount == iterations,
            "Expected MapStyleManager.isReady to be true in all \(iterations) iterations, got \(readyCount)"
        )
    }

    /// Verify style URL is generated consistently without race conditions.
    @Test("Style URL generation is consistent")
    func styleURLGenerationIsConsistent() async throws {
        let iterations = 5
        var urlCount = 0

        for _ in 1 ... iterations {
            let styleManager = await MapStyleManager()
            await styleManager.prepareInitialStyle()

            let hasURL = await styleManager.currentRenderStyleURL != nil
            if hasURL {
                urlCount += 1
            }
        }

        #expect(
            urlCount == iterations,
            "Expected style URL in all \(iterations) iterations, got \(urlCount)"
        )
    }
}
