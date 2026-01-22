import Foundation
import Testing

@Suite("StyleJSONBuilder Trail Configuration Tests")
struct StyleJSONBuilderTrailConfigTests {
    @Test("buildRenderStyle includes trails when enabled in configuration")
    func renderStyleIncludesTrailsWhenEnabled() throws {
        // Given: Configuration with ONLY hiking trails enabled (others disabled)
        // This tests that the configuration is actually being used
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        // When: Building render style
        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .standard,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: MockContourProvider()
        )

        // Then: Style should contain trail layer (because hiking is enabled)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let layers = json["layers"] as? [[String: Any]]
        else {
            Issue.record("Failed to parse style JSON")
            return
        }
        let layerIds = layers.compactMap { $0["id"] as? String }

        #expect(layerIds.contains("trails"))
    }

    @Test("buildRenderStyle excludes trails when disabled in configuration")
    func renderStyleExcludesTrailsWhenDisabled() throws {
        // Given: Configuration with all trails disabled
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        // When: Building render style
        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .standard,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: MockContourProvider()
        )

        // Then: Style should NOT contain trail layer
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let layers = json["layers"] as? [[String: Any]]
        else {
            Issue.record("Failed to parse style JSON")
            return
        }
        let layerIds = layers.compactMap { $0["id"] as? String }

        #expect(!layerIds.contains("trails"))
    }

    @Test("buildRenderStyle uses configuration for trail filter - only hiking enabled")
    func renderStyleUsesConfigForTrailFilter() throws {
        // Given: Configuration with ONLY hiking enabled
        // This specifically tests that the configuration passed affects the trail filter,
        // not just whether the layer is included/excluded
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        // When: Building render style
        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .standard,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: MockContourProvider()
        )

        // Then: Trail layer filter should include hiking but not cycling/horse
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let layers = json["layers"] as? [[String: Any]]
        else {
            Issue.record("Failed to parse style JSON")
            return
        }
        let trailsLayer = layers.first { $0["id"] as? String == "trails" }

        #expect(trailsLayer != nil, "Trails layer should exist")

        let filter = trailsLayer?["filter"] as? [Any]
        #expect(filter != nil, "Filter should exist")

        // With only hiking enabled, the filter should be:
        // ["all", condition1, condition2] - the hiking filter directly
        // NOT ["any", hikingFilter, cyclingFilter, horseFilter]
        let filterOp = filter?.first as? String
        #expect(
            filterOp == "all",
            "With only one activity enabled, filter should be 'all' (single filter), not 'any' (combined filters)"
        )
    }
}
