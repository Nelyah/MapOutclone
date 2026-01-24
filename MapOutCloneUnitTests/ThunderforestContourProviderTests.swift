import Foundation
import Testing

@Suite("ThunderforestContourProvider Tests")
struct ThunderforestContourProviderTests {
    @Test("TileJSON URL has correct format")
    func tileJSONURLHasCorrectFormat() {
        let provider = ThunderforestContourProvider()

        #expect(provider.tileJSONURL.contains("tile.thunderforest.com"))
        #expect(provider.tileJSONURL.contains("thunderforest.outdoors-v2.json"))
        #expect(provider.tileJSONURL.contains("apikey="))
    }

    @Test("Tile URL template has correct placeholders")
    func tileURLTemplateHasCorrectPlaceholders() {
        let provider = ThunderforestContourProvider()

        #expect(provider.tileURLTemplate.contains("{z}"))
        #expect(provider.tileURLTemplate.contains("{x}"))
        #expect(provider.tileURLTemplate.contains("{y}"))
        #expect(provider.tileURLTemplate.contains(".pbf"))
        #expect(provider.tileURLTemplate.contains("apikey="))
    }

    @Test("Provider metadata is correct")
    func providerMetadataIsCorrect() {
        let provider = ThunderforestContourProvider()

        #expect(provider.sourceLayerIdentifier == "elevation")
        #expect(provider.elevationProperty == "height")
        #expect(provider.minZoom == 9)
        #expect(provider.maxZoom == 14)
    }

    @Test("Auth host is set for Thunderforest")
    func authHostIsSetForThunderforest() {
        let provider = ThunderforestContourProvider()

        #expect(provider.authHost == "tile.thunderforest.com")
        #expect(provider.authorizationHeader() == nil) // URL-based auth only
    }
}
