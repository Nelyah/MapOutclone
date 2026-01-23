import Foundation
import Testing

@Suite("BaseLayerInjector Tests")
struct BaseLayerInjectorTests {
    // MARK: - Test Fixtures

    /// Creates a minimal style JSON with one vector source and one layer.
    private func createTestStyle() -> [String: Any] {
        [
            "version": 8,
            "name": "Test Style",
            "sources": [
                "openmaptiles": [
                    "type": "vector",
                    "tiles": ["https://example.com/{z}/{x}/{y}.pbf"],
                    "minzoom": 0,
                    "maxzoom": 14,
                ],
            ],
            "layers": [
                [
                    "id": "water",
                    "type": "fill",
                    "source": "openmaptiles",
                    "source-layer": "water",
                ],
                [
                    "id": "roads",
                    "type": "line",
                    "source": "openmaptiles",
                    "source-layer": "transportation",
                ],
            ],
        ]
    }

    // MARK: - Tests

    @Test("Injects base layers for each original layer")
    func injectsBaseLayers() throws {
        let style = createTestStyle()
        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let layers = try #require(result["layers"] as? [[String: Any]])

        // Should have 4 layers: water-base, water, roads-base, roads
        #expect(layers.count == 4)

        // Check base layers exist
        let layerIDs = layers.compactMap { $0["id"] as? String }
        #expect(layerIDs.contains("water-base"))
        #expect(layerIDs.contains("roads-base"))
        #expect(layerIDs.contains("water"))
        #expect(layerIDs.contains("roads"))
    }

    @Test("Base layers reference base source")
    func baseLayersReferenceBaseSource() throws {
        let style = createTestStyle()
        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let layers = try #require(result["layers"] as? [[String: Any]])
        let waterBase = try #require(layers.first { ($0["id"] as? String) == "water-base" })

        #expect(waterBase["source"] as? String == "openmaptiles-base")
    }

    @Test("Base layers have no maxzoom (allows overzooming)")
    func baseLayersHaveNoMaxZoom() throws {
        let style = createTestStyle()
        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let layers = try #require(result["layers"] as? [[String: Any]])
        let waterBase = try #require(layers.first { ($0["id"] as? String) == "water-base" })

        // No maxzoom allows overzooming when online tiles are unavailable
        #expect(waterBase["maxzoom"] == nil)
    }

    @Test("Original layers get minzoom 7")
    func originalLayersGetMinZoom7() throws {
        let style = createTestStyle()
        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let layers = try #require(result["layers"] as? [[String: Any]])
        let water = try #require(layers.first { ($0["id"] as? String) == "water" })

        #expect(water["minzoom"] as? Int == 7)
    }

    @Test("Original source gets minzoom 7")
    func originalSourceGetsMinZoom7() throws {
        let style = createTestStyle()
        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let sources = try #require(result["sources"] as? [String: Any])
        let openmaptiles = try #require(sources["openmaptiles"] as? [String: Any])

        #expect(openmaptiles["minzoom"] as? Int == 7)
    }

    @Test("Layers from other sources are unchanged")
    func otherSourceLayersUnchanged() throws {
        var style = createTestStyle()
        guard var layers = style["layers"] as? [[String: Any]] else {
            Issue.record("Failed to get layers from test style")
            return
        }
        layers.append([
            "id": "satellite",
            "type": "raster",
            "source": "satellite-tiles",
        ])
        style["layers"] = layers

        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let resultLayers = try #require(result["layers"] as? [[String: Any]])
        let satellite = try #require(resultLayers.first { ($0["id"] as? String) == "satellite" })

        // Should not have minzoom added
        #expect(satellite["minzoom"] == nil)
        // Should not have a satellite-base layer
        let layerIDs = resultLayers.compactMap { $0["id"] as? String }
        #expect(!layerIDs.contains("satellite-base"))
    }

    @Test("Base layer preserves original filters and paint")
    func baseLayerPreservesFiltersAndPaint() throws {
        var style = createTestStyle()
        guard var layers = style["layers"] as? [[String: Any]] else {
            Issue.record("Failed to get layers from test style")
            return
        }
        layers[0]["filter"] = ["==", "class", "ocean"]
        layers[0]["paint"] = ["fill-color": "#0000ff"]
        style["layers"] = layers

        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let resultLayers = try #require(result["layers"] as? [[String: Any]])
        let waterBase = try #require(resultLayers.first { ($0["id"] as? String) == "water-base" })

        #expect(waterBase["filter"] != nil)
        #expect(waterBase["paint"] != nil)
    }

    @Test("Removes existing maxzoom from base layers to allow overzooming")
    func removesExistingMaxZoomFromBaseLayers() throws {
        var style = createTestStyle()
        guard var layers = style["layers"] as? [[String: Any]] else {
            Issue.record("Failed to get layers from test style")
            return
        }
        layers[0]["maxzoom"] = 4 // Original has maxzoom 4
        style["layers"] = layers

        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        let resultLayers = try #require(result["layers"] as? [[String: Any]])
        let waterBase = try #require(resultLayers.first { ($0["id"] as? String) == "water-base" })

        // maxzoom is removed to allow overzooming (golden rule: never blank map)
        #expect(waterBase["maxzoom"] == nil)
    }

    @Test("Handles style with no layers")
    func handlesEmptyLayers() {
        let style: [String: Any] = [
            "version": 8,
            "name": "Empty",
            "sources": ["openmaptiles": ["type": "vector"]],
        ]

        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        // Should not crash and layers key should be absent or empty
        let layers = result["layers"] as? [[String: Any]]
        #expect(layers == nil || layers?.isEmpty == true)
    }

    @Test("Handles style with empty layers array")
    func handlesEmptyLayersArray() {
        let style: [String: Any] = [
            "version": 8,
            "name": "Empty",
            "sources": ["openmaptiles": ["type": "vector"]],
            "layers": [] as [[String: Any]],
        ]

        let result = BaseLayerInjector.injectBaseLayers(
            into: style,
            sourceID: "openmaptiles",
            baseSourceID: "openmaptiles-base"
        )

        // Should not crash and return empty layers
        let layers = result["layers"] as? [[String: Any]]
        #expect(layers?.isEmpty == true)
    }
}
