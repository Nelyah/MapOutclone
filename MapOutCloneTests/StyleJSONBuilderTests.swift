import Foundation
import Testing

@testable import MapOutClone

@Suite("StyleJSONBuilder Tests")
struct StyleJSONBuilderTests {
    @Test("Vector download style includes hillshade source and layer")
    func vectorDownloadStyleIncludesHillshadeSourceAndLayer() throws {
        let mergedStyleData = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: minimalVectorStyleData(),
            contourProvider: MockContourProvider(),
            configuration: MapLayerConfiguration(),
            includeAllForDownload: true
        )

        let styleJSON = try jsonObject(from: mergedStyleData)
        let sources = styleJSON["sources"] as? [String: Any]
        let layers = styleJSON["layers"] as? [[String: Any]]

        #expect(sources?[SourceID.terrainDEM.identifier] != nil)
        #expect(
            layers?.contains(where: { layer in
                guard let id = layer["id"] as? String else { return false }
                return id == LayerID.hillshade.identifier
            }) == true
        )
    }

    @Test("Vector render style excludes hillshade download overlay")
    func vectorRenderStyleExcludesHillshadeDownloadOverlay() throws {
        let mergedStyleData = try StyleJSONBuilder.addContoursToStyle(
            baseStyleData: minimalVectorStyleData(),
            contourProvider: MockContourProvider(),
            configuration: MapLayerConfiguration(),
            includeAllForDownload: false
        )

        let styleJSON = try jsonObject(from: mergedStyleData)
        let sources = styleJSON["sources"] as? [String: Any]
        let layers = styleJSON["layers"] as? [[String: Any]]

        #expect(sources?[SourceID.terrainDEM.identifier] == nil)
        #expect(
            layers?.contains(where: { layer in
                guard let id = layer["id"] as? String else { return false }
                return id == LayerID.hillshade.identifier
            }) == false
        )
    }

    /// Returns a minimal valid vector style document.
    ///
    /// - Returns: JSON data suitable for `StyleJSONBuilder.addContoursToStyle`.
    private func minimalVectorStyleData() throws -> Data {
        let style: [String: Any] = [
            "version": 8,
            "name": "TestBase",
            "sources": [
                SourceID.openmaptiles.identifier: [
                    "type": "vector",
                    "url": "https://example.com/vector.json",
                ],
            ],
            "layers": [
                [
                    "id": "background",
                    "type": "background",
                    "paint": ["background-color": "#ffffff"],
                ],
            ],
        ]

        return try JSONSerialization.data(withJSONObject: style, options: [])
    }

    /// Parses style JSON data into a dictionary.
    ///
    /// - Parameter data: Raw style JSON data.
    /// - Returns: Decoded top-level JSON object.
    private func jsonObject(from data: Data) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: data, options: [])
        guard let dictionary = object as? [String: Any] else {
            throw NSError(
                domain: "StyleJSONBuilderTests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Expected top-level dictionary"]
            )
        }
        return dictionary
    }
}
