import Foundation
import Testing

@Suite("StyleJSONBuilder Download/Render Tests")
struct StyleJSONBuilderDownloadRenderTests {
    // MARK: - Download Style Tests

    @Test("Download style includes all sources")
    func downloadStyleIncludesAllSources() throws {
        let contourProvider = makeTestContourProvider()
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?[SourceID.rasterTiles.identifier] != nil)
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Download style includes all layers")
    func downloadStyleIncludesAllLayers() throws {
        let contourProvider = makeTestContourProvider()
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
        #expect(layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(layerIDs.contains(LayerID.contourLabel.identifier))
    }

    @Test("Download style includes hillshade source and layer for deterministic DEM caching")
    func downloadStyleIncludesHillshadeSourceAndLayer() throws {
        let contourProvider = makeTestContourProvider()
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(sources?[SourceID.terrainDEM.identifier] != nil)
        #expect(layerIDs.contains(LayerID.hillshade.identifier))
    }

    // MARK: - Render Style Tests

    @Test("Render style excludes contour layers when disabled")
    func renderStyleExcludesContourLayersWhenDisabled() throws {
        let contourProvider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(!layerIDs.contains(LayerID.contour.identifier))
        #expect(!layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(!layerIDs.contains(LayerID.contourLabel.identifier))
    }

    @Test("Render style includes contour source even when layers disabled")
    func renderStyleIncludesContourSourceEvenWhenLayersDisabled() throws {
        let contourProvider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        // Source must exist so tiles can be found in cache
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Render style includes contour layers when enabled")
    func renderStyleIncludesContourLayersWhenEnabled() throws {
        let contourProvider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
    }

    // MARK: - Vector Style Merging Tests

    @Test("Merging contours adds source to vector style")
    func mergingContoursAddsSourceToVectorStyle() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "TestStyle",
            "sources": ["base": ["type": "vector", "url": "https://example.com"]],
            "layers": [["id": "background", "type": "background"]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let contourProvider = makeTestContourProvider()
        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: contourProvider,
            configuration: MapLayerConfiguration()
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?["base"] != nil, "Should preserve base source")
        #expect(sources?[SourceID.contours.identifier] != nil, "Should add contour source")
    }

    @Test("Merging contours adds layers to vector style")
    func mergingContoursAddsLayersToVectorStyle() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "TestStyle",
            "sources": ["base": ["type": "vector", "url": "https://example.com"]],
            "layers": [["id": "background", "type": "background"]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let contourProvider = makeTestContourProvider()
        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: contourProvider,
            configuration: MapLayerConfiguration()
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains("background"), "Should preserve base layer")
        #expect(layerIDs.contains(LayerID.contour.identifier), "Should add contour layer")
    }

    @Test("Merging contours can exclude layers")
    func mergingContoursCanExcludeLayers() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "TestStyle",
            "sources": ["base": ["type": "vector", "url": "https://example.com"]],
            "layers": [["id": "background", "type": "background"]],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let contourProvider = makeTestContourProvider()
        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: contourProvider,
            configuration: config
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(sources?[SourceID.contours.identifier] != nil, "Should still add source")
        #expect(!layerIDs.contains(LayerID.contour.identifier), "Should not add layer")
    }

    @Test("Merging preserves original style properties")
    func mergingPreservesOriginalStyleProperties() throws {
        let baseStyle: [String: Any] = [
            "version": 8,
            "name": "Liberty",
            "glyphs": "https://example.com/fonts/{fontstack}/{range}.pbf",
            "sprite": "https://example.com/sprite",
            "sources": ["base": ["type": "vector"]],
            "layers": [],
        ]
        let baseData = try JSONSerialization.data(withJSONObject: baseStyle)

        let contourProvider = makeTestContourProvider()
        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: contourProvider,
            configuration: MapLayerConfiguration()
        )

        let json = try JSONSerialization.jsonObject(with: result) as? [String: Any]

        let name = json?["name"] as? String
        let glyphs = json?["glyphs"] as? String
        let sprite = json?["sprite"] as? String

        #expect(name == "Liberty")
        #expect(glyphs == "https://example.com/fonts/{fontstack}/{range}.pbf")
        #expect(sprite == "https://example.com/sprite")
    }
}
