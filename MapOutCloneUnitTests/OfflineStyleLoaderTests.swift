import Foundation
import Testing

@Suite("OfflineStyleLoader Tests", .serialized)
struct OfflineStyleLoaderTests {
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
}
