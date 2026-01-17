// MapOutCloneUnitTests/StyleOverlayTests.swift
import Foundation
import Testing

@Suite("StyleOverlay Protocol Tests")
struct StyleOverlayTests {
    @Test("Overlay provides correct identifiers")
    func overlayProvidesCorrectIdentifiers() {
        let overlay = MockOverlay(
            overlayID: "test-overlay",
            sourceID: SourceID.contours,
            layerIDs: [LayerID.contour]
        )

        #expect(overlay.overlayID == "test-overlay")
        #expect(overlay.sourceID == SourceID.contours)
        #expect(overlay.layerIDs == [LayerID.contour])
    }
}

// MARK: - Mock for testing

/// A mock implementation of StyleOverlay for testing purposes.
struct MockOverlay: StyleOverlay {
    var overlayID: String
    var sourceID: SourceID
    var layerIDs: [LayerID]
    var requiresProgrammaticSource: Bool = false

    /// Returns mock source JSON for testing.
    func sourceJSON() -> [String: Any]? {
        ["type": "vector", "url": "https://test.com"]
    }

    /// Returns mock layer JSON for testing.
    func layersJSON() -> [[String: Any]] {
        [["id": "test-layer", "type": "line", "source": sourceID.identifier]]
    }
}
