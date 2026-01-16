import Foundation
import Testing

@Suite("RasterStyleBuilder Tests")
struct RasterStyleBuilderTests {
    /// Ensures buildStyleJSON returns valid JSON containing the style name.
    @Test("buildStyleJSON returns valid JSON with name")
    func buildStyleJSONReturnsValidJSONWithName() throws {
        let jsonString = RasterStyleBuilder.buildStyleJSON(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "RasterTest"
        )

        let data = try #require(jsonString.data(using: .utf8))
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        #expect(json?["name"] as? String == "RasterTest")
    }

    /// Ensures buildStyleJSON includes the raster tile URL template.
    @Test("buildStyleJSON includes raster tile URL template")
    func buildStyleJSONIncludesTileURLTemplate() throws {
        let tileURL = "https://example.com/{z}/{x}/{y}.png"
        let jsonString = RasterStyleBuilder.buildStyleJSON(
            tileURLTemplate: tileURL
        )

        let data = try #require(jsonString.data(using: .utf8))
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]
        let rasterSource = sources?[SourceID.rasterTiles.identifier] as? [String: Any]
        let tiles = rasterSource?["tiles"] as? [String]

        #expect(tiles?.first == tileURL)
    }

    /// Ensures createStyleURL writes a JSON file to disk.
    @Test("createStyleURL writes a file")
    func createStyleURLWritesAFile() throws {
        let url = try #require(RasterStyleBuilder.createStyleURL(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "RasterTest",
            filename: "raster_test.json"
        ))
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(FileManager.default.fileExists(atPath: url.path))
        let data = try Data(contentsOf: url)
        #expect(!data.isEmpty)
    }

    /// Ensures createStyleURLThrowing writes a JSON file and returns its URL.
    @Test("createStyleURLThrowing writes a file")
    func createStyleURLThrowingWritesAFile() throws {
        let url = try RasterStyleBuilder.createStyleURLThrowing(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "RasterTestThrowing",
            filename: "raster_test_throwing.json"
        )
        defer { try? FileManager.default.removeItem(at: url) }

        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(json?["name"] as? String == "RasterTestThrowing")
    }
}
