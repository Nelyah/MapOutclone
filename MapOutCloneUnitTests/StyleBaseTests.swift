import Foundation
import Testing

@Suite("StyleBase Tests")
struct StyleBaseTests {
    @Test("Raster base provides correct tile URL")
    func rasterBaseProvidesCorrectTileURL() {
        let base = StyleBase.raster(tileURL: "https://tiles.com/{z}/{x}/{y}.png", name: "terrain")

        if case .raster(let url, let name) = base {
            #expect(url == "https://tiles.com/{z}/{x}/{y}.png")
            #expect(name == "terrain")
        } else {
            Issue.record("Expected raster case")
        }
    }

    @Test("Vector base provides style data")
    func vectorBaseProvidesStyleData() throws {
        let json: [String: Any] = ["version": 8, "name": "Test"]
        let data = try JSONSerialization.data(withJSONObject: json)
        let base = StyleBase.vector(baseStyleData: data)

        if case .vector(let styleData) = base {
            #expect(styleData == data)
        } else {
            Issue.record("Expected vector case")
        }
    }
}
