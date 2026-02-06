import Foundation
@testable import MapOutClone
import Testing

/// Integration tests for BundledTilesConfig that require access to the app bundle.
/// These tests run in the integration test target where Bundle.main is the app bundle.
@Suite("BundledTilesConfig Integration Tests")
struct BundledTilesConfigIntegrationTests {
    @Test("baseSourceJSON uses tiles array format (not url)")
    func baseSourceJSONUsesTilesArray() throws {
        // MapLibre iOS requires "tiles" array format for local mbtiles files.
        // Using "url" causes silent failure where tiles don't render.
        // See: https://github.com/maplibre/maplibre-native/issues/1366

        // This test MUST run in integration tests where Bundle.main is the app bundle.
        // In unit tests, mbtilesConfig returns nil because Bundle.main is the test bundle.
        let sourceJSON = try #require(
            BundledTilesConfig.baseSourceJSON,
            "baseSourceJSON should not be nil - is world-base.mbtiles in the bundle?"
        )

        #expect(sourceJSON["tiles"] != nil, "Should use 'tiles' array format")
        #expect(sourceJSON["url"] == nil, "Should NOT use 'url' format (MapLibre iOS bug)")

        let tiles = try #require(sourceJSON["tiles"] as? [String], "tiles should be an array of strings")
        #expect(tiles.count == 1)
        #expect(tiles[0].hasPrefix("mbtiles://"))
    }

    @Test("mbtilesConfig is available in app bundle")
    func mbtilesConfigAvailable() throws {
        // Ensure the mbtiles file is correctly bundled
        let config = try #require(
            BundledTilesConfig.mbtilesConfig,
            "mbtilesConfig should not be nil - is world-base.mbtiles in the bundle?"
        )

        #expect(config.sourceID == "openmaptiles-base")
        #expect(config.maxZoom == 6)
        #expect(config.mbtilesURL.absoluteString.hasPrefix("mbtiles://"))
    }
}
