import Foundation
import Testing

@Suite("Tile URL Parsing Tests")
struct TileURLParsingTests {
    @Test("parses standard pbf tile URL")
    func parsesPbfTileURL() {
        let url = URL(string: "https://tiles.openfreemap.org/planet/14/8529/5765.pbf")!
        let coords = TileURLParser.parse(url)

        #expect(coords?.zoom == 14)
        #expect(coords?.tileX == 8529)
        #expect(coords?.tileY == 5765)
    }

    @Test("parses png terrain tile URL")
    func parsesPngTileURL() {
        let url = URL(string: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/8529/5765.png")!
        let coords = TileURLParser.parse(url)

        #expect(coords?.zoom == 14)
        #expect(coords?.tileX == 8529)
        #expect(coords?.tileY == 5765)
    }

    @Test("parses Thunderforest contour URL with query params")
    func parsesThunderforestURL() {
        let url = URL(string: "https://tile.thunderforest.com/thunderforest.outdoors-v2/12/2048/1365.pbf?apikey=abc123")!
        let coords = TileURLParser.parse(url)

        #expect(coords?.zoom == 12)
        #expect(coords?.tileX == 2048)
        #expect(coords?.tileY == 1365)
    }

    @Test("parses Thunderforest vector.pbf contour URL")
    func parsesThunderforestVectorPbfURL() {
        let url = URL(string: "https://a.tile.thunderforest.com/thunderforest.outdoors-v2/10/535/360.vector.pbf?apikey=abc123")!
        let coords = TileURLParser.parse(url)

        #expect(coords?.zoom == 10)
        #expect(coords?.tileX == 535)
        #expect(coords?.tileY == 360)
    }

    @Test("returns nil for non-tile URL")
    func returnsNilForNonTileURL() {
        let url = URL(string: "https://example.com/styles/outdoor.json")!
        let coords = TileURLParser.parse(url)

        #expect(coords == nil)
    }

    @Test("returns nil for malformed tile path")
    func returnsNilForMalformedPath() {
        let url = URL(string: "https://tiles.example.com/abc/def.pbf")!
        let coords = TileURLParser.parse(url)

        #expect(coords == nil)
    }
}
