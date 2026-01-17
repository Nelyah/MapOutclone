import Foundation
import Testing

@Suite("RasterStyleBuilder Tests")
struct RasterStyleBuilderTests {
    // MARK: - buildStyleJSON

    /// Ensures buildStyleJSON returns valid JSON with expected top-level keys.
    @Test("Raster style JSON contains version and name")
    func rasterStyleJSONContainsVersionAndName() throws {
        let json = RasterStyleBuilder.buildStyleJSON(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "TestStyle",
            includeContours: false
        )

        let data = try #require(json.data(using: .utf8))
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(object?["version"] as? Int == 8)
        #expect(object?["name"] as? String == "TestStyle")
    }

    /// Ensures raster sources are present when building JSON.
    @Test("Raster style JSON includes raster source")
    func rasterStyleJSONIncludesRasterSource() throws {
        let json = RasterStyleBuilder.buildStyleJSON(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            includeContours: false
        )

        let data = try #require(json.data(using: .utf8))
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = object?["sources"] as? [String: Any]
        #expect(sources?[SourceID.rasterTiles.identifier] != nil)
    }

    // MARK: - saveToTemporaryFile

    /// Ensures saveToTemporaryFile writes JSON to disk.
    @Test("saveToTemporaryFile writes file to temp directory")
    func saveToTemporaryFileWritesFile() throws {
        let json = "{\"version\": 8}"
        let filename = "raster_style_test.json"
        let url = RasterStyleBuilder.saveToTemporaryFile(json, filename: filename)

        let savedURL = try #require(url)
        #expect(FileManager.default.fileExists(atPath: savedURL.path))
        #expect(savedURL.lastPathComponent == filename)
    }

    // MARK: - createStyleURL

    /// Ensures createStyleURL returns a non-nil URL for valid inputs.
    @Test("createStyleURL returns a URL for valid inputs")
    func createStyleURLReturnsURL() {
        let url = RasterStyleBuilder.createStyleURL(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "TestStyle",
            filename: "raster_style_create.json"
        )
        #expect(url != nil)
    }

    /// Ensures createStyleURLThrowing creates a file and returns its URL.
    @Test("createStyleURLThrowing writes file and returns URL")
    func createStyleURLThrowingWritesFile() throws {
        let url = try RasterStyleBuilder.createStyleURLThrowing(
            tileURLTemplate: "https://example.com/{z}/{x}/{y}.png",
            styleName: "TestStyle",
            filename: "raster_style_throwing.json"
        )
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
