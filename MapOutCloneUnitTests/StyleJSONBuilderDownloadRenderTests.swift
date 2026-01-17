import Foundation
import Testing

@Suite("StyleJSONBuilder Download/Render Tests")
struct StyleJSONBuilderDownloadRenderTests {
    // MARK: - Download Style Tests

    @Test("Download style includes all sources")
    func downloadStyleIncludesAllSources() throws {
        let contourProvider = MapTilerContourProvider()
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        #expect(sources?[SourceID.rasterTiles.identifier] != nil)
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Download style includes all layers")
    func downloadStyleIncludesAllLayers() throws {
        let contourProvider = MapTilerContourProvider()
        let data = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
        #expect(layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(layerIDs.contains(LayerID.contourLabel.identifier))
    }

    // MARK: - Render Style Tests

    @Test("Render style excludes contour layers when disabled")
    func renderStyleExcludesContourLayersWhenDisabled() throws {
        let contourProvider = MapTilerContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(!layerIDs.contains(LayerID.contour.identifier))
        #expect(!layerIDs.contains(LayerID.contourIndex.identifier))
        #expect(!layerIDs.contains(LayerID.contourLabel.identifier))
    }

    @Test("Render style includes contour source even when layers disabled")
    func renderStyleIncludesContourSourceEvenWhenLayersDisabled() throws {
        let contourProvider = MapTilerContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = false

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sources = json?["sources"] as? [String: Any]

        // Source must exist so tiles can be found in cache
        #expect(sources?[SourceID.contours.identifier] != nil)
    }

    @Test("Render style includes contour layers when enabled")
    func renderStyleIncludesContourLayersWhenEnabled() throws {
        let contourProvider = MapTilerContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        let data = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: "https://example.com/{z}/{x}/{y}.png",
            configuration: config,
            contourProvider: contourProvider
        )

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let layers = json?["layers"] as? [[String: Any]] ?? []
        let layerIDs = layers.compactMap { $0["id"] as? String }

        #expect(layerIDs.contains(LayerID.contour.identifier))
    }
}
