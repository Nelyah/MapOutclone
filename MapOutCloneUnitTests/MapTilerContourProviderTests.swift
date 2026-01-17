import Foundation
import Testing

@Suite("MapTilerContourProvider Tests")
struct MapTilerContourProviderTests {
    /// Verifies the TileJSON URL includes the contours v2 endpoint and API key.
    @Test("TileJSON URL includes contours endpoint and API key")
    func tileJSONURLIncludesEndpointAndKey() {
        let provider = MapTilerContourProvider()
        let url = provider.tileJSONURL

        #expect(url.contains("contours-v2"))
        #expect(url.contains("tiles.json"))
        #expect(url.contains("key="))
    }

    /// Verifies the tile URL template includes the z/x/y placeholders and API key.
    @Test("Tile URL template includes placeholders and API key")
    func tileURLTemplateIncludesPlaceholdersAndKey() {
        let provider = MapTilerContourProvider()
        let url = provider.tileURLTemplate

        #expect(url.contains("{z}/{x}/{y}.pbf"))
        #expect(url.contains("contours-v2"))
        #expect(url.contains("key="))
    }

    /// Verifies provider metadata matches expected MapTiler schema.
    @Test("Provider metadata matches expected MapTiler schema")
    func providerMetadataMatchesExpectedSchema() {
        let provider = MapTilerContourProvider()

        #expect(provider.sourceLayerIdentifier == "contour")
        #expect(provider.elevationProperty == "height")
        #expect(provider.minZoom <= provider.maxZoom)
    }

    /// Verifies auth host matches the TileJSON URL host.
    @Test("Auth host matches TileJSON URL host")
    func authHostMatchesTileJSONHost() {
        let provider = MapTilerContourProvider()
        let host = URL(string: provider.tileJSONURL)?.host

        #expect(provider.authHost == host)
    }
}
