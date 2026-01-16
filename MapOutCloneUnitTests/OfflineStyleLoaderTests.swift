import Foundation
import Testing

@Suite("OfflineStyleLoader Tests", .serialized)
struct OfflineStyleLoaderTests {
    /// Ensures missing offline style files are reported as missing.
    @Test("Missing offline style returns missing status")
    func missingOfflineStyleReturnsMissingStatus() throws {
        let url = expectedOfflineStyleURL()
        removeOfflineStyleFile(at: url)

        let status = OfflineStyleLoader.offlineStyleStatus()
        switch status {
        case let .missing(missingURL):
            #expect(missingURL == url)
            #expect(!FileManager.default.fileExists(atPath: missingURL.path))
        default:
            Issue.record("Expected missing status, got \(status)")
        }
    }

    /// Ensures invalid JSON produces an invalid status.
    @Test("Invalid JSON returns invalid status")
    func invalidJSONReturnsInvalidStatus() throws {
        let url = expectedOfflineStyleURL()
        removeOfflineStyleFile(at: url)
        try writeOfflineStyle(at: url, contents: "not-json")
        defer { removeOfflineStyleFile(at: url) }

        let status = OfflineStyleLoader.offlineStyleStatus()
        switch status {
        case let .invalid(invalidURL, error):
            #expect(invalidURL == url)
            #expect(error is OfflineStyleError)
        default:
            Issue.record("Expected invalid status, got \(status)")
        }
    }

    /// Ensures valid JSON produces an available status.
    @Test("Valid JSON returns available status")
    func validJSONReturnsAvailableStatus() throws {
        let url = expectedOfflineStyleURL()
        removeOfflineStyleFile(at: url)
        try writeOfflineStyle(at: url, contents: "{}")
        defer { removeOfflineStyleFile(at: url) }

        let status = OfflineStyleLoader.offlineStyleStatus()
        switch status {
        case let .available(availableURL):
            #expect(availableURL == url)
        default:
            Issue.record("Expected available status, got \(status)")
        }
    }

    /// Ensures styles with a tileJSON URL are marked invalid.
    @Test("TileJSON URL marks offline style invalid")
    func tileJSONURLMarksStyleInvalid() throws {
        let url = expectedOfflineStyleURL()
        removeOfflineStyleFile(at: url)
        let styleJSON = """
        {
          "version": 8,
          "sources": {
            "openmaptiles": {
              "type": "vector",
              "url": "file:///tmp/tilejson.json"
            }
          },
          "layers": []
        }
        """
        try writeOfflineStyle(at: url, contents: styleJSON)
        defer { removeOfflineStyleFile(at: url) }

        let status = OfflineStyleLoader.offlineStyleStatus()
        switch status {
        case let .invalid(_, error):
            guard let offlineError = error as? OfflineStyleError else {
                Issue.record("Expected OfflineStyleError, got \(error)")
                return
            }
            switch offlineError {
            case .tileJSONNotResolved:
                #expect(true)
            default:
                Issue.record("Expected tileJSONNotResolved, got \(offlineError)")
            }
        default:
            Issue.record("Expected invalid status, got \(status)")
        }
    }

    /// Ensures styles with explicit tile templates are marked available.
    @Test("Explicit tile templates keep offline style available")
    func explicitTilesKeepStyleAvailable() throws {
        let url = expectedOfflineStyleURL()
        removeOfflineStyleFile(at: url)
        let styleJSON = """
        {
          "version": 8,
          "sources": {
            "openmaptiles": {
              "type": "vector",
              "tiles": ["https://tiles.example.com/{z}/{x}/{y}.pbf"]
            }
          },
          "layers": []
        }
        """
        try writeOfflineStyle(at: url, contents: styleJSON)
        defer { removeOfflineStyleFile(at: url) }

        let status = OfflineStyleLoader.offlineStyleStatus()
        switch status {
        case let .available(availableURL):
            #expect(availableURL == url)
        default:
            Issue.record("Expected available status, got \(status)")
        }
    }

    /// Ensures TileJSON parsing returns tile templates.
    @Test("TileJSON parsing returns tiles")
    func tileJSONParsingReturnsTiles() throws {
        let tileJSON = """
        {
          "tiles": [
            "https://tiles.example.com/{z}/{x}/{y}.pbf"
          ]
        }
        """
        let data = Data(tileJSON.utf8)
        let tiles = try OfflineStyleLoader.parseTileURLs(from: data)
        #expect(tiles == ["https://tiles.example.com/{z}/{x}/{y}.pbf"])
    }

    /// Ensures missing TileJSON tiles throws.
    @Test("TileJSON parsing missing tiles throws")
    func tileJSONParsingMissingTilesThrows() {
        let data = Data("{\"name\":\"missing\"}".utf8)
        #expect(throws: OfflineStyleError.self) {
            _ = try OfflineStyleLoader.parseTileURLs(from: data)
        }
    }

    /// Ensures the MBTiles config matches the expected defaults.
    @Test("MBTiles config uses expected defaults")
    func mbtilesConfigUsesExpectedDefaults() {
        let hasBaseTiles = OfflineStyleLoader.hasBaseTiles
        let config = OfflineStyleLoader.mbtilesConfig

        #expect(hasBaseTiles == (config != nil))

        guard let config else { return }

        #expect(config.sourceID == "\(OfflineStyleLoader.mainVectorSourceID)-base")
        #expect(config.maxZoom == 6)
        #expect(config.mbtilesURL.absoluteString.hasPrefix("mbtiles://"))
    }

    /// Returns the expected offline style URL regardless of current status.
    private func expectedOfflineStyleURL() -> URL {
        switch OfflineStyleLoader.offlineStyleStatus() {
        case let .missing(url):
            url
        case let .available(url):
            url
        case let .invalid(url, _):
            url
        }
    }

    /// Writes a style JSON string to the offline style path, creating directories if needed.
    private func writeOfflineStyle(at url: URL, contents: String) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try contents.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Removes the offline style file if it exists.
    private func removeOfflineStyleFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
