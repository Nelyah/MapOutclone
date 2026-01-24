import Foundation
import Testing

@Suite("MapLayerConfiguration Tests")
struct MapLayerConfigurationTests {
    @Test("Default configuration has contours enabled")
    func defaultConfigurationHasContoursEnabled() {
        let config = MapLayerConfiguration()
        #expect(config.contoursEnabled == true)
    }

    @Test("Default configuration has hillshade enabled")
    func defaultConfigurationHasHillshadeEnabled() {
        let config = MapLayerConfiguration()
        #expect(config.hillshadeEnabled == true)
    }

    @Test("Cache key reflects contours state")
    func cacheKeyReflectsContoursState() {
        var config = MapLayerConfiguration()
        let enabledKey = config.cacheKey

        config.contoursEnabled = false
        let disabledKey = config.cacheKey

        #expect(enabledKey != disabledKey)
        #expect(enabledKey.contains("c1"))
        #expect(disabledKey.contains("c0"))
    }

    @Test("Cache key reflects hillshade state")
    func cacheKeyReflectsHillshadeState() {
        var config = MapLayerConfiguration()
        let enabledKey = config.cacheKey

        config.hillshadeEnabled = false
        let disabledKey = config.cacheKey

        #expect(enabledKey != disabledKey)
        #expect(enabledKey.contains("h1"))
        #expect(disabledKey.contains("h0"))
    }

    @Test("Configuration is Equatable")
    func configurationIsEquatable() {
        let config1 = MapLayerConfiguration()
        var config2 = MapLayerConfiguration()

        #expect(config1 == config2)

        config2.contoursEnabled = false
        #expect(config1 != config2)
    }

    @Test("Configuration is Hashable")
    func configurationIsHashable() {
        let config1 = MapLayerConfiguration()
        var config2 = MapLayerConfiguration()
        config2.contoursEnabled = false

        var set: Set<MapLayerConfiguration> = []
        set.insert(config1)
        set.insert(config2)

        #expect(set.count == 2)
    }

    @Test("Configuration is Codable")
    func configurationIsCodable() throws {
        var original = MapLayerConfiguration()
        original.contoursEnabled = false
        original.hillshadeEnabled = true

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MapLayerConfiguration.self, from: encoded)

        #expect(decoded == original)
    }

    // MARK: - isEnabled Tests

    @Test("isEnabled returns true for contours when enabled")
    func isEnabledReturnsTrueForContoursWhenEnabled() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        #expect(config.isEnabled(overlay) == true)
    }

    @Test("isEnabled returns false for contours when disabled")
    func isEnabledReturnsFalseForContoursWhenDisabled() {
        let provider = makeTestContourProvider()
        let overlay = ContourOverlay(provider: provider)
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        #expect(config.isEnabled(overlay) == false)
    }

    @Test("isEnabled returns true for hillshade when enabled")
    func isEnabledReturnsTrueForHillshadeWhenEnabled() {
        let overlay = HillshadeOverlay()
        var config = MapLayerConfiguration()
        config.hillshadeEnabled = true

        #expect(config.isEnabled(overlay) == true)
    }

    @Test("isEnabled returns false for hillshade when disabled")
    func isEnabledReturnsFalseForHillshadeWhenDisabled() {
        let overlay = HillshadeOverlay()
        var config = MapLayerConfiguration()
        config.hillshadeEnabled = false

        #expect(config.isEnabled(overlay) == false)
    }

    @Test("isEnabled defaults to true for unknown overlays")
    func isEnabledDefaultsToTrueForUnknownOverlays() {
        let overlay = MockOverlay(overlayID: "future-overlay", sourceID: .contours, layerIDs: [])
        let config = MapLayerConfiguration()

        #expect(config.isEnabled(overlay) == true)
    }
}
