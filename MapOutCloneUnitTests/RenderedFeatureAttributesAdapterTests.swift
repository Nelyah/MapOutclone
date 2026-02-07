import Foundation
import Testing

@Suite("RenderedFeatureAttributesAdapter Tests")
struct RenderedFeatureAttributesAdapterTests {
    /// Verifies adapter stringifies common attribute value types.
    @Test("Adapter normalizes raw attributes")
    func adapterNormalizesRawAttributes() {
        let attributes = RenderedFeatureAttributesAdapter.adapt(rawAttributes: [
            "osm_id": NSNumber(value: 12_345),
            "osm_type": "way",
            "is_open": true,
        ])

        #expect(attributes.firstInt64Value(for: ["osm_id"]) == 12_345)
        #expect(attributes.firstStringValue(for: ["osm_type"]) == "way")
        #expect(attributes.firstStringValue(for: ["is_open"]) == "true")
    }
}
