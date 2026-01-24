// MapOutCloneUnitTests/ContourDownloadTests.swift
import Foundation
import Testing

/// Tests to verify contour tiles are properly included in offline downloads.
/// These tests help diagnose why contours might not appear in downloaded regions.
@Suite("Contour Download Tests")
struct ContourDownloadTests {
    // MARK: - Download Style Tests

    /// Verify the download style includes the contour source.
    /// If this fails, contour tiles won't be downloaded with offline regions.
    @Test("Download style includes contour source")
    func downloadStyleIncludesContourSource() throws {
        let provider = makeTestContourProvider()

        // Build the download style for terrain (raster) style
        let styleData = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: provider
        )

        let styleJSON = try JSONSerialization.jsonObject(with: styleData) as? [String: Any]
        let sources = styleJSON?["sources"] as? [String: Any]

        // Verify contour source exists
        let contourSource = sources?[SourceID.contours.identifier] as? [String: Any]
        #expect(contourSource != nil, "Download style MUST include contour source for offline downloads")

        // Verify it's a vector source with the correct URL
        #expect(contourSource?["type"] as? String == "vector", "Contour source should be vector type")
        let url = contourSource?["url"] as? String
        #expect(url == provider.tileJSONURL, "Contour source URL should match provider's TileJSON URL")
    }

    /// Verify the download style includes contour layers.
    /// If layers are missing, MapLibre won't know how to render the downloaded tiles.
    @Test("Download style includes all contour layers")
    func downloadStyleIncludesContourLayers() throws {
        let provider = makeTestContourProvider()

        let styleData = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: provider
        )

        let styleJSON = try JSONSerialization.jsonObject(with: styleData) as? [String: Any]
        let layers = styleJSON?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        // Verify all three contour layers exist
        #expect(layerIDs.contains(LayerID.contour.identifier),
                "Download style must include regular contour layer")
        #expect(layerIDs.contains(LayerID.contourIndex.identifier),
                "Download style must include index contour layer")
        #expect(layerIDs.contains(LayerID.contourLabel.identifier),
                "Download style must include contour label layer")
    }

    /// Verify the contour-only download style has correct structure.
    /// This style is used to download contour tiles separately.
    @Test("Contour-only style has correct structure for downloading")
    func contourOnlyStyleHasCorrectStructure() throws {
        let provider = makeTestContourProvider()

        let styleData = try StyleJSONBuilder.buildContourOnlyStyle(using: provider)
        let styleJSON = try JSONSerialization.jsonObject(with: styleData) as? [String: Any]

        // Verify version
        #expect(styleJSON?["version"] as? Int == 8, "Style must be version 8")

        // Verify source
        let sources = styleJSON?["sources"] as? [String: Any]
        let contourSource = sources?[SourceID.contours.identifier] as? [String: Any]
        #expect(contourSource != nil, "Contour-only style must have contour source")
        #expect(contourSource?["type"] as? String == "vector", "Contour source should be vector type")

        // Verify source uses TileJSON URL format (minzoom/maxzoom come from TileJSON response)
        let url = contourSource?["url"] as? String
        #expect(url == provider.tileJSONURL, "Contour source URL should match provider's TileJSON URL")
        #expect(url?.contains(".json") == true, "Contour source should use TileJSON URL format")

        // Verify layers
        let layers = styleJSON?["layers"] as? [[String: Any]] ?? []
        #expect(layers.count == 3, "Should have exactly 3 contour layers")
    }

    /// Verify that the default contour provider in production is ThunderforestContourProvider.
    /// This confirms the production code switch from MapTiler to Thunderforest.
    @Test("Production MapStyleManager uses Thunderforest contour provider")
    func productionMapStyleManagerUsesThunderforestContourProvider() throws {
        // Create manager with default (production) dependencies
        let manager = MapStyleManager()

        // Get the download style URL for terrain (raster style)
        let url = try manager.downloadStyleURL(for: .terrain)

        // Read the generated style JSON file
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let contourSource = sources?[SourceID.contours.identifier] as? [String: Any]
        let tileJSONURL = contourSource?["url"] as? String

        // Verify it uses Thunderforest (not MapTiler)
        #expect(tileJSONURL?.contains("tile.thunderforest.com") == true)
        #expect(tileJSONURL?.contains("thunderforest.outdoors-v2.json") == true)
    }
}
