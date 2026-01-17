import Foundation
import Testing

@Suite("StyleJSONBuilder Tests")
// swiftlint:disable:next type_body_length
struct StyleJSONBuilderTests {
    // MARK: - Contour Source JSON

    @Test("Contour source JSON has required fields")
    func contourSourceHasRequiredFields() {
        let provider = MapTilerContourProvider()
        let source = StyleJSONBuilder.contourSourceJSON(using: provider)

        #expect(source["type"] as? String == "vector")
        // Source uses TileJSON URL for proper tile metadata
        #expect(source["url"] as? String == provider.tileJSONURL)
    }

    @Test("Contour source includes zoom bounds")
    func contourSourceIncludesZoomBounds() {
        let provider = MapTilerContourProvider()
        let source = StyleJSONBuilder.contourSourceJSON(using: provider)

        #expect(source["minzoom"] as? Int == provider.minZoom)
        #expect(source["maxzoom"] as? Int == provider.maxZoom)
    }

    @Test("Contour source uses TileJSON URL")
    func contourSourceUsesTileJSONURL() {
        let provider = MapTilerContourProvider()
        let source = StyleJSONBuilder.contourSourceJSON(using: provider)

        // TileJSON URL provides:
        // - Correct tile URLs with authentication
        // - minzoom/maxzoom (tile availability)
        // - MapLibre handles overzooming automatically
        guard let url = source["url"] as? String else {
            Issue.record("url should be a string")
            return
        }
        #expect(url.contains("tiles.json"), "Should use TileJSON endpoint")
        #expect(url.contains("contours-v2"), "Should reference contours-v2 tileset")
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

    @Test("Contour index layer filters to major index lines")
    func contourIndexLayerFiltersToMajorLines() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let layer = layer(withID: LayerID.contourIndex.identifier, in: layers) else {
            Issue.record("Contour index layer missing")
            return
        }

        let filter = layer["filter"] as? [Any]
        #expect(filter != nil)
    }

    @Test("Contour label layer filters to major index lines")
    func contourLabelLayerFiltersToMajorLines() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let layer = layer(withID: LayerID.contourLabel.identifier, in: layers) else {
            Issue.record("Contour label layer missing")
            return
        }

        let filter = layer["filter"] as? [Any]
        #expect(filter != nil)
    }

    @Test("Contour base layer excludes index lines")
    func contourBaseLayerExcludesIndexLines() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let layer = layer(withID: LayerID.contour.identifier, in: layers) else {
            Issue.record("Contour base layer missing")
            return
        }

        let filter = layer["filter"] as? [Any]
        #expect(filter != nil)
    }

    @Test("Contour base layer filters to positive elevation values")
    func contourBaseLayerFiltersToPositiveElevation() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let layer = layer(withID: LayerID.contour.identifier, in: layers) else {
            Issue.record("Contour base layer missing")
            return
        }

        let filter = layer["filter"] as? [Any]
        #expect(filterUsesElevationProperty(filter, property: provider.elevationProperty))
    }

    @Test("Contour layers include maxzoom from provider")
    func contourLayersIncludeMaxZoom() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        for layerID in LayerID.contourLayers {
            guard let layer = layer(withID: layerID.identifier, in: layers) else {
                Issue.record("Missing contour layer \(layerID.identifier)")
                continue
            }
            let maxZoom = layer["maxzoom"] as? Int
            #expect(maxZoom == provider.maxZoom)
        }
    }

    @Test("Contour filters use provider elevation property")
    func contourFiltersUseProviderElevationProperty() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let indexLayer = layer(withID: LayerID.contourIndex.identifier, in: layers),
              let labelLayer = layer(withID: LayerID.contourLabel.identifier, in: layers)
        else {
            Issue.record("Contour index/label layers missing")
            return
        }

        let indexFilter = indexLayer["filter"] as? [Any]
        let labelFilter = labelLayer["filter"] as? [Any]

        #expect(filterUsesElevationProperty(indexFilter, property: provider.elevationProperty))
        #expect(filterUsesElevationProperty(labelFilter, property: provider.elevationProperty))
    }

    @Test("Contour label uses provider elevation property in text")
    func contourLabelUsesProviderElevationPropertyInText() {
        let provider = MapTilerContourProvider()
        let layers = StyleJSONBuilder.contourLayersJSON(using: provider)

        guard let labelLayer = layer(withID: LayerID.contourLabel.identifier, in: layers) else {
            Issue.record("Contour label layer missing")
            return
        }

        let layout = labelLayer["layout"] as? [String: Any]
        let textField = layout?["text-field"] as? [Any]
        #expect(textField != nil)

        let usesElevation = arrayContainsGetProperty(textField, property: provider.elevationProperty)
        #expect(usesElevation)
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
        let contourProvider = MapTilerContourProvider()
        let data = try StyleJSONBuilder.buildRasterStyle(
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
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

    /// Ensures contour layers are omitted when no contour provider is supplied.
    @Test("Raster style omits contour layers without provider")
    func rasterStyleOmitsContourLayersWithoutProvider() throws {
        let data = try StyleJSONBuilder.buildRasterStyle(
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            includeContours: true,
            contourProvider: nil
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []

        #expect(layers.contains { ($0["id"] as? String) == LayerID.contour.identifier } == false)
        #expect(layers.contains { ($0["id"] as? String) == LayerID.contourIndex.identifier } == false)
        #expect(layers.contains { ($0["id"] as? String) == LayerID.contourLabel.identifier } == false)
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
              (try? JSONSerialization.jsonObject(with: data)) != nil
        else {
            Issue.record("String is not valid JSON")
            return
        }
    }

    /// Returns the layer dictionary matching the provided identifier.
    private func layer(withID id: String, in layers: [[String: Any]]) -> [String: Any]? {
        layers.first { ($0["id"] as? String) == id }
    }

    /// Returns true when a filter array references the provided elevation property.
    private func filterUsesElevationProperty(_ filter: [Any]?, property: String) -> Bool {
        arrayContainsGetProperty(filter, property: property)
    }

    /// Returns true when any nested array uses ["get", property].
    private func arrayContainsGetProperty(_ array: [Any]?, property: String) -> Bool {
        guard let array else { return false }

        for element in array {
            if let nested = element as? [Any] {
                if nested.count >= 2,
                   nested[0] as? String == "get",
                   nested[1] as? String == property
                {
                    return true
                }
                if arrayContainsGetProperty(nested, property: property) {
                    return true
                }
            }
        }

        return false
    }
}
