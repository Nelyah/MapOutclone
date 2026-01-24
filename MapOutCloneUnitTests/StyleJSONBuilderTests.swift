import Foundation
import Testing

@Suite("StyleJSONBuilder Tests")
struct StyleJSONBuilderTests {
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
        let contourProvider = makeTestContourProvider()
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
        let provider = makeTestContourProvider()
        let data = try StyleJSONBuilder.buildContourOnlyStyle(using: provider)

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(json != nil)
        #expect(json?["version"] as? Int == 8)
        #expect(json?["name"] as? String == "ContourStyle")
    }

    @Test("Contour only style contains only contour source")
    func contourOnlyStyleContainsOnlyContourSource() throws {
        let provider = makeTestContourProvider()
        let data = try StyleJSONBuilder.buildContourOnlyStyle(using: provider)

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?.count == 1)
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Contour only style string returns valid JSON")
    func contourOnlyStyleStringReturnsValidJSON() {
        let provider = makeTestContourProvider()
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
}
