// MapOutCloneUnitTests/ContourURLClassificationTests.swift
import Foundation
import Testing

/// Tests for URL classification logic used by OfflineNetworkBlocker.
///
/// BUG CONTEXT: Contour TileJSON URLs were being blocked because they contain "contours",
/// but TileJSON is metadata (not a tile) and must be allowed through for MapLibre to
/// discover tile endpoints.
///
/// The fix extracts URL classification into testable logic:
/// - TileJSON URLs (.json) should be ALLOWED
/// - Actual tile URLs (.pbf) should be subject to blocking rules
@Suite("Contour URL Classification Tests")
struct ContourURLClassificationTests {
    // MARK: - TileJSON URL Tests

    /// BUG: TileJSON URL was blocked because it contains "contours".
    /// TileJSON is metadata needed to discover tile endpoints - it must be allowed.
    @Test("TileJSON URL should NOT be classified as blockable contour request")
    func tileJSONURLShouldNotBeBlockable() {
        let tileJSONURL = "https://api.maptiler.com/tiles/contours-v2/tiles.json?key=abc123"

        let classification = ContourURLClassifier.classify(tileJSONURL)

        #expect(
            classification != .contourTile,
            """
            TileJSON URL should NOT be classified as a contour tile!
            TileJSON is metadata needed by MapLibre to discover tile endpoints.
            Without TileJSON, MapLibre can't load contours even if tiles are cached.
            URL: \(tileJSONURL)
            """
        )
        #expect(
            classification == .tileJSON,
            "TileJSON URL should be classified as tileJSON resource"
        )
    }

    /// TileJSON URLs from different providers should all be classified correctly.
    @Test("Various TileJSON URL patterns are classified as tileJSON")
    func variousTileJSONPatterns() {
        let tileJSONURLs = [
            "https://api.maptiler.com/tiles/contours-v2/tiles.json?key=abc123",
            "https://example.com/v1/contours/tiles.json",
            "https://tiles.example.org/contour-data/tiles.json?token=xyz",
        ]

        for url in tileJSONURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .tileJSON,
                "URL should be tileJSON: \(url)"
            )
        }
    }

    // MARK: - Contour Tile URL Tests

    /// Actual contour tile requests (.pbf) should be classified as contour tiles.
    @Test("Contour tile URLs (.pbf) should be classified as contour tiles")
    func contourTileURLsShouldBeClassifiedAsContourTiles() {
        let tileURLs = [
            "https://api.maptiler.com/tiles/contours-v2/10/534/355.pbf?key=abc123",
            "https://example.com/contours/{z}/{x}/{y}.pbf",
            "https://tiles.example.org/v1/contour/12/2048/1365.pbf",
        ]

        for url in tileURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .contourTile,
                "URL should be contourTile: \(url)"
            )
        }
    }

    // MARK: - Non-Contour URL Tests

    /// Regular tile URLs (not containing "contours") should be classified as regular tiles.
    @Test("Non-contour tile URLs should be classified as regular tiles")
    func nonContourTileURLs() {
        let regularTileURLs = [
            "https://api.maptiler.com/tiles/v3/10/534/355.pbf",
            "https://example.com/planet/10/534/355.pbf",
        ]

        for url in regularTileURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .regularTile,
                "URL should be regularTile: \(url)"
            )
        }
    }

    /// Style, font, and sprite URLs should be classified as resources.
    @Test("Resource URLs should be classified as resources")
    func resourceURLs() {
        let resourceURLs = [
            "https://api.maptiler.com/styles/v1/outdoors",
            "https://api.maptiler.com/fonts/Open%20Sans%20Regular/0-255.pbf",
            "https://api.maptiler.com/sprites/default",
            "https://example.com/glyphs/font/0-255.pbf",
        ]

        for url in resourceURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .resource,
                "URL should be resource: \(url)"
            )
        }
    }

    /// Unknown URLs should be classified as other.
    @Test("Unknown URLs should be classified as other")
    func unknownURLs() {
        let otherURLs = [
            "https://api.maptiler.com/attribution",
            "https://example.com/some/random/path",
        ]

        for url in otherURLs {
            let classification = ContourURLClassifier.classify(url)
            #expect(
                classification == .other,
                "URL should be other: \(url)"
            )
        }
    }
}
