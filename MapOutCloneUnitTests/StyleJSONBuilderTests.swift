import Foundation
import Testing

@Suite("StyleJSONBuilder Tests")
struct StyleJSONBuilderTests {
    // MARK: - Contour Source JSON

    @Test("Contour source JSON has required fields")
    func contourSourceHasRequiredFields() {
        let provider = MapTilerContourProvider()
        let source = StyleJSONBuilder.contourSourceJSON(using: provider)

        #expect(source["type"] as? String == "vector")
        #expect(source["minzoom"] as? Int == provider.minZoom)
        #expect(source["maxzoom"] as? Int == provider.maxZoom)
        #expect(source["tiles"] != nil)
    }

    @Test("Contour source includes tile URL template")
    func contourSourceIncludesTileURL() {
        let provider = MapTilerContourProvider()
        let source = StyleJSONBuilder.contourSourceJSON(using: provider)

        guard let tiles = source["tiles"] as? [String] else {
            Issue.record("tiles should be an array of strings")
            return
        }
        #expect(tiles.count == 1)
        #expect(tiles[0] == provider.tileURLTemplate)
    }

    // MARK: - Contour Layers JSON

    @Test("Contour layers JSON contains three layers")
    func contourLayersContainsThreeLayers() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        #expect(layers.count == 3)
    }

    @Test("Contour layers use LayerID identifiers")
    func contourLayersUseLayerIDIdentifiers() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
        #expect(layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(layerIDs.contains(LayerID.contourLabel.identifier))
    }

    @Test("Contour layers use SourceID identifier")
    func contourLayersUseSourceIDIdentifier() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        for layer in layers {
            let sourceID = layer["source"] as? String
            #expect(sourceID == SourceID.contours.identifier)
        }
    }

    @Test("Contour layers have correct types")
    func contourLayersHaveCorrectTypes() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        let typesByID = Dictionary(uniqueKeysWithValues: layers.compactMap { layer -> (String, String)? in
            guard let id = layer["id"] as? String,
                  let type = layer["type"] as? String
            else { return nil }
            return (id, type)
        })

        #expect(typesByID[LayerID.contour.identifier] == "line")
        #expect(typesByID[LayerID.contourIndex.identifier] == "line")
        #expect(typesByID[LayerID.contourLabel.identifier] == "symbol")
    }

    // MARK: - Raster Style

    @Test("Raster style builds valid JSON")
    func rasterStyleBuildsValidJSON() throws {
        let data = try StyleJSONBuilder.buildRasterStyle(
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            name: "TestRaster"
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(json != nil)
        #expect(json?["version"] as? Int == 8)
        #expect(json?["name"] as? String == "TestRaster")
    }

    @Test("Raster style includes contours by default")
    func rasterStyleIncludesContoursByDefault() throws {
        let data = try StyleJSONBuilder.buildRasterStyle(
            tileURL: "https://example.com/{z}/{x}/{y}.png"
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?[SourceID.contours.identifier] != nil)
        #expect(sources?[SourceID.rasterTiles.identifier] != nil)
    }

    @Test("Raster style can exclude contours")
    func rasterStyleCanExcludeContours() throws {
        let data = try StyleJSONBuilder.buildRasterStyle(
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            includeContours: false
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?[SourceID.contours.identifier] == nil)
        #expect(sources?[SourceID.rasterTiles.identifier] != nil)
    }

    // MARK: - Contour Only Style

    @Test("Contour only style builds valid JSON")
    func contourOnlyStyleBuildsValidJSON() throws {
        let provider = MapTilerContourProvider()
        let data = try StyleJSONBuilder.buildContourOnlyStyle(using: provider)

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(json != nil)
        #expect(json?["version"] as? Int == 8)
        #expect(json?["name"] as? String == "ContourStyle")
    }

    @Test("Contour only style contains only contour source")
    func contourOnlyStyleContainsOnlyContourSource() throws {
        let provider = MapTilerContourProvider()
        let data = try StyleJSONBuilder.buildContourOnlyStyle(using: provider)

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?.count == 1)
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Contour only style string returns valid JSON")
    func contourOnlyStyleStringReturnsValidJSON() {
        let provider = MapTilerContourProvider()
        guard let string = StyleJSONBuilder.buildContourOnlyStyleString(using: provider) else {
            Issue.record("buildContourOnlyStyleString returned nil")
            return
        }

        guard let data = string.data(using: .utf8),
              let _ = try? JSONSerialization.jsonObject(with: data)
        else {
            Issue.record("String is not valid JSON")
            return
        }
    }
}
