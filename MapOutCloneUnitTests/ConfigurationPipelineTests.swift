import Foundation
import Testing

/// Tests that MapLayerConfiguration flows correctly through all style-building paths.
///
/// These tests verify the fix for the P1 finding where vector styles ignored layer toggles.
/// The root cause was `addContoursToStyle` accepting `includeLayers: Bool` instead of the
/// full `MapLayerConfiguration`, which caused only the contours toggle to be respected.
/// After the fix, the full configuration propagates to `OverlayRegistry.jsonOverlays()`.
@Suite("Configuration Pipeline Tests")
struct ConfigurationPipelineTests {
    // MARK: - Helpers

    private func makeBaseVectorStyle() throws -> Data {
        let style: [String: Any] = [
            "version": 8,
            "name": "TestVectorStyle",
            "sources": ["openmaptiles": ["type": "vector", "url": "https://example.com"]],
            "layers": [["id": "background", "type": "background"]],
        ]
        return try JSONSerialization.data(withJSONObject: style)
    }

    private func layerIDs(from data: Data) throws -> [String] {
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        return layers.compactMap { $0["id"] as? String }
    }

    private func sourceIDs(from data: Data) throws -> [String] {
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any] ?? [:]
        return Array(sources.keys)
    }

    // MARK: - Vector Style: addContoursToStyle

    @Test("Vector style with trails disabled excludes trail layers")
    func vectorStyleTrailsDisabledExcludesTrailLayers() throws {
        let baseData = try makeBaseVectorStyle()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: config
        )

        let ids = try layerIDs(from: result)
        #expect(!ids.contains(LayerID.trails.identifier), "Trail layer should be excluded when all trails disabled")
    }

    @Test("Vector style with trails enabled includes trail layers")
    func vectorStyleTrailsEnabledIncludesTrailLayers() throws {
        let baseData = try makeBaseVectorStyle()
        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: config
        )

        let ids = try layerIDs(from: result)
        #expect(ids.contains(LayerID.trails.identifier), "Trail layer should be included when hiking enabled")
    }

    @Test("Vector style with contours disabled excludes contour layers")
    func vectorStyleContoursDisabledExcludesContourLayers() throws {
        let baseData = try makeBaseVectorStyle()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: config
        )

        let ids = try layerIDs(from: result)
        #expect(!ids.contains(LayerID.contour.identifier), "Contour layer should be excluded when disabled")
        #expect(!ids.contains(LayerID.contourIndex.identifier))
        #expect(!ids.contains(LayerID.contourLabel.identifier))
    }

    @Test("Vector style with contours disabled still includes contour source")
    func vectorStyleContoursDisabledStillIncludesSource() throws {
        let baseData = try makeBaseVectorStyle()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: config
        )

        let sources = try sourceIDs(from: result)
        #expect(sources.contains(SourceID.contours.identifier), "Source must exist for cache hits")
    }

    @Test("Vector style includeAllForDownload overrides configuration")
    func vectorStyleIncludeAllForDownloadOverridesConfig() throws {
        let baseData = try makeBaseVectorStyle()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false

        let result = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: config,
            includeAllForDownload: true
        )

        let ids = try layerIDs(from: result)
        #expect(ids.contains(LayerID.contour.identifier), "Download style must include contour layer regardless of config")
        #expect(ids.contains(LayerID.trails.identifier), "Download style must include trail layer regardless of config")
    }

    // MARK: - Raster Style: buildRenderStyle / buildDownloadStyle

    @Test("Raster render style with contours disabled excludes contour layers")
    func rasterRenderStyleContoursDisabledExcludesLayers() throws {
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: MockContourProvider()
        )

        let ids = try layerIDs(from: data)
        #expect(!ids.contains(LayerID.contour.identifier))
    }

    @Test("Raster render style with contours enabled includes contour layers")
    func rasterRenderStyleContoursEnabledIncludesLayers() throws {
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: MockContourProvider()
        )

        let ids = try layerIDs(from: data)
        #expect(ids.contains(LayerID.contour.identifier))
    }

    @Test("Raster download style includes all layers regardless of config")
    func rasterDownloadStyleIncludesAllLayers() throws {
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: MockContourProvider()
        )

        let ids = try layerIDs(from: data)
        #expect(ids.contains(LayerID.contour.identifier), "Download must include contour")
        #expect(ids.contains(LayerID.trails.identifier), "Download must include trails")
    }

    // MARK: - Parity: Raster and Vector paths produce same toggle behavior

    @Test("Raster and vector paths both respect trails toggle consistently")
    func rasterAndVectorPathsBothRespectTrailsToggle() throws {
        var configTrailsOff = MapLayerConfiguration()
        configTrailsOff.hikingTrailsEnabled = false
        configTrailsOff.cyclingTrailsEnabled = false
        configTrailsOff.horseTrailsEnabled = false
        configTrailsOff.skiTrailsEnabled = false

        // Raster render path
        let rasterData = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: configTrailsOff,
            contourProvider: MockContourProvider()
        )
        let rasterIDs = try layerIDs(from: rasterData)

        // Vector render path
        let baseData = try makeBaseVectorStyle()
        let vectorData = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: baseData,
            contourProvider: MockContourProvider(),
            configuration: configTrailsOff
        )
        let vectorIDs = try layerIDs(from: vectorData)

        // Both should exclude trails
        #expect(!rasterIDs.contains(LayerID.trails.identifier), "Raster path should exclude trails")
        #expect(!vectorIDs.contains(LayerID.trails.identifier), "Vector path should exclude trails")
    }
}
