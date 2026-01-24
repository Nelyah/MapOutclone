// MapOutCloneUnitTests/StyleJSONBuilderUnifiedTests.swift
import Foundation
import Testing

@Suite("StyleJSONBuilder Unified Tests")
struct StyleJSONBuilderUnifiedTests {
    /// Tests that building a style with raster base includes overlay sources and layers.
    @Test("buildStyle with raster base includes overlays")
    func buildStyleWithRasterBaseIncludesOverlays() throws {
        let provider = makeTestContourProvider()
        let overlays: [StyleOverlay] = [ContourOverlay(provider: provider)]
        let config = MapLayerConfiguration()

        let data = try StyleJSONBuilder.buildStyle(
            base: .raster(tileURL: "https://tiles.com/{z}/{x}/{y}.png", name: "test"),
            overlays: overlays,
            configuration: config,
            includeAllForDownload: false
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(sources?[SourceID.contours.identifier] != nil)
        #expect(layerIDs.contains(LayerID.contour.identifier))
    }

    /// Tests that configuration is respected when not downloading (disabled contours excluded).
    @Test("buildStyle respects configuration when not downloading")
    func buildStyleRespectsConfigurationWhenNotDownloading() throws {
        let provider = makeTestContourProvider()
        let overlays: [StyleOverlay] = [ContourOverlay(provider: provider)]
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildStyle(
            base: .raster(tileURL: "https://tiles.com/{z}/{x}/{y}.png", name: "test"),
            overlays: overlays,
            configuration: config,
            includeAllForDownload: false
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        // Source should still be included for cache hits
        #expect(sources?[SourceID.contours.identifier] != nil)
        // But layers should be excluded
        #expect(!layerIDs.contains(LayerID.contour.identifier))
    }

    /// Tests that all layers are included for download even when disabled in config.
    @Test("buildStyle includes all layers for download")
    func buildStyleIncludesAllLayersForDownload() throws {
        let provider = makeTestContourProvider()
        let overlays: [StyleOverlay] = [ContourOverlay(provider: provider)]
        var config = MapLayerConfiguration()
        config.contoursEnabled = false // Disabled but should still include for download

        let data = try StyleJSONBuilder.buildStyle(
            base: .raster(tileURL: "https://tiles.com/{z}/{x}/{y}.png", name: "test"),
            overlays: overlays,
            configuration: config,
            includeAllForDownload: true
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
    }

    /// Tests that vector base style is preserved and overlays are merged.
    @Test("buildStyle with vector base merges overlays")
    func buildStyleWithVectorBaseMergesOverlays() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "Liberty",
            "sources": ["base": ["type": "vector"]],
            "layers": [["id": "background", "type": "background"]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let provider = makeTestContourProvider()
        let overlays: [StyleOverlay] = [ContourOverlay(provider: provider)]
        let config = MapLayerConfiguration()

        let data = try StyleJSONBuilder.buildStyle(
            base: .vector(baseStyleData: baseData),
            overlays: overlays,
            configuration: config,
            includeAllForDownload: false
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        // Should preserve base
        #expect(json?["name"] as? String == "Liberty")
        #expect(sources?["base"] != nil)
        #expect(layerIDs.contains("background"))

        // Should add overlays
        #expect(sources?[SourceID.contours.identifier] != nil)
        #expect(layerIDs.contains(LayerID.contour.identifier))
    }

    // MARK: - Base Layer Injection Tests

    /// Tests that vector base style injects base layers for render path.
    @Test("buildStyle with vector base injects base layers for render")
    func buildStyleWithVectorBaseInjectsBaseLayersForRender() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "Liberty",
            "sources": [
                "openmaptiles": ["type": "vector", "tiles": ["https://tiles.com/{z}/{x}/{y}.pbf"]],
            ],
            "layers": [
                ["id": "water", "type": "fill", "source": "openmaptiles"],
                ["id": "roads", "type": "line", "source": "openmaptiles"],
            ],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let data = try StyleJSONBuilder.buildStyle(
            base: .vector(baseStyleData: baseData),
            overlays: [],
            configuration: MapLayerConfiguration(),
            includeAllForDownload: false // Render path
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }
        let sources = json?["sources"] as? [String: Any]
        let mainSource = sources?["openmaptiles"] as? [String: Any]

        // Should have base layers
        #expect(layerIDs.contains("water-base"))
        #expect(layerIDs.contains("roads-base"))
        // Original layers should still exist
        #expect(layerIDs.contains("water"))
        #expect(layerIDs.contains("roads"))
        // Main source should have minzoom 7
        #expect(mainSource?["minzoom"] as? Int == 7)
    }

    /// Tests that vector base style does NOT inject base layers for download path.
    @Test("buildStyle with vector base skips base layers for download")
    func buildStyleWithVectorBaseSkipsBaseLayersForDownload() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "Liberty",
            "sources": [
                "openmaptiles": ["type": "vector", "tiles": ["https://tiles.com/{z}/{x}/{y}.pbf"]],
            ],
            "layers": [
                ["id": "water", "type": "fill", "source": "openmaptiles"],
                ["id": "roads", "type": "line", "source": "openmaptiles"],
            ],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let data = try StyleJSONBuilder.buildStyle(
            base: .vector(baseStyleData: baseData),
            overlays: [],
            configuration: MapLayerConfiguration(),
            includeAllForDownload: true // Download path
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }
        let sources = json?["sources"] as? [String: Any]
        let mainSource = sources?["openmaptiles"] as? [String: Any]

        // Should NOT have base layers for download
        #expect(!layerIDs.contains("water-base"))
        #expect(!layerIDs.contains("roads-base"))
        // Original layers should exist unchanged
        #expect(layerIDs.contains("water"))
        #expect(layerIDs.contains("roads"))
        // Main source should NOT have minzoom constraint
        #expect(mainSource?["minzoom"] == nil || mainSource?["minzoom"] as? Int == 0)
    }

    // MARK: - Local Fonts Tests

    @Test("Vector style uses local glyphs URL when fonts bundled")
    func vectorStyleUsesLocalGlyphs() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "glyphs": "https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf",
            "sources": [:] as [String: Any],
            "layers": [] as [[String: Any]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let result = try StyleJSONBuilder.buildStyle(
            base: .vector(baseStyleData: baseData),
            overlays: [],
            configuration: MapLayerConfiguration(),
            includeAllForDownload: false
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]
        let glyphs = json?["glyphs"] as? String

        // Should use local file:// URL if fonts are bundled
        if BundledFontsConfig.hasBundledFonts {
            #expect(glyphs?.hasPrefix("file://") == true)
        }
        #expect(glyphs?.contains("{fontstack}") == true)
        #expect(glyphs?.contains("{range}.pbf") == true)
    }

    @Test("Download style also uses local glyphs URL")
    func downloadStyleUsesLocalGlyphs() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "glyphs": "https://remote.example.com/fonts/{fontstack}/{range}.pbf",
            "sources": [:] as [String: Any],
            "layers": [] as [[String: Any]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let result = try StyleJSONBuilder.buildStyle(
            base: .vector(baseStyleData: baseData),
            overlays: [],
            configuration: MapLayerConfiguration(),
            includeAllForDownload: true // Download path
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]
        let glyphs = json?["glyphs"] as? String

        // Both render AND download paths should use local fonts
        if BundledFontsConfig.hasBundledFonts {
            #expect(glyphs?.hasPrefix("file://") == true)
        }
    }
}
