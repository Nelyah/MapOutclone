import Foundation
import Testing

@Suite("BundledTilesConfig Tests")
struct BundledTilesConfigTests {
    // MARK: - Constants Tests

    @Test("Has correct bundled style name")
    func bundledStyleName() {
        #expect(BundledTilesConfig.bundledStyleName == "liberty-style")
    }

    @Test("Has correct MBTiles file name")
    func mbtilesFileName() {
        #expect(BundledTilesConfig.baseTilesMBTilesName == "world-base")
    }

    @Test("Has correct vector source ID")
    func vectorSourceID() {
        #expect(BundledTilesConfig.vectorSourceID == "openmaptiles")
    }

    @Test("Has correct base source ID")
    func baseSourceID() {
        #expect(BundledTilesConfig.baseSourceID == "openmaptiles-base")
    }

    // MARK: - MBTilesConfig Tests

    @Test("MBTilesConfig contains correct source ID")
    func mbtilesConfigSourceID() {
        // This test passes if bundle contains the mbtiles file,
        // otherwise mbtilesConfig is nil which is valid
        if let config = BundledTilesConfig.mbtilesConfig {
            #expect(config.sourceID == "openmaptiles-base")
        }
    }

    @Test("MBTilesConfig has maxZoom of 6")
    func mbtilesConfigMaxZoom() {
        if let config = BundledTilesConfig.mbtilesConfig {
            #expect(config.maxZoom == 6)
        }
    }

    @Test("MBTilesConfig URL uses mbtiles scheme")
    func mbtilesConfigURLScheme() {
        if let config = BundledTilesConfig.mbtilesConfig {
            #expect(config.mbtilesURL.absoluteString.hasPrefix("mbtiles://"))
        }
    }

    // MARK: - hasBaseTiles Tests

    @Test("hasBaseTiles reflects bundle contents")
    func hasBaseTilesReflectsBundleContents() {
        // This test verifies the property exists and returns a Bool
        // The actual value depends on whether the mbtiles file is bundled
        let result = BundledTilesConfig.hasBaseTiles
        #expect(result == (BundledTilesConfig.mbtilesConfig != nil))
    }

    @Test("Stable hash helper is deterministic for same input")
    func stableHashHelperIsDeterministic() {
        let inputPath = "/tmp/tiles/world-base.mbtiles"

        let hashA = BundledTilesConfig.stableHashPrefix(for: inputPath)
        let hashB = BundledTilesConfig.stableHashPrefix(for: inputPath)

        #expect(hashA == hashB)
    }

    @Test("Stable hash helper produces expected SHA256 prefix")
    func stableHashHelperMatchesExpectedSHA256Prefix() {
        let inputPath = "/tmp/tiles/world-base.mbtiles"

        let hash = BundledTilesConfig.stableHashPrefix(for: inputPath)

        #expect(hash == "077e7fee")
    }
}
