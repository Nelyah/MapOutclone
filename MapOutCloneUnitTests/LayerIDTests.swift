import Testing

@Suite("LayerID Tests")
struct LayerIDTests {
    // MARK: - Contour Layer IDs

    @Test("Contour layer ID matches existing codebase naming")
    func contourLayerIDMatchesExisting() {
        #expect(LayerID.contour.identifier == "contour")
    }

    @Test("Contour index layer ID matches existing codebase naming")
    func contourIndexLayerIDMatchesExisting() {
        #expect(LayerID.contourIndex.identifier == "contour_index")
    }

    @Test("Contour label layer ID matches existing codebase naming")
    func contourLabelLayerIDMatchesExisting() {
        #expect(LayerID.contourLabel.identifier == "contour_label")
    }

    @Test("All contour layers use correct namespace")
    func allContourLayersUseCorrectNamespace() {
        for layerID in LayerID.contourLayers {
            #expect(layerID.namespace == .contour)
        }
    }

    @Test("Contour layers collection contains all three layers")
    func contourLayersContainsAllThree() {
        let identifiers = LayerID.contourLayers.map(\.identifier)
        #expect(identifiers.contains("contour"))
        #expect(identifiers.contains("contour_index"))
        #expect(identifiers.contains("contour_label"))
        #expect(LayerID.contourLayers.count == 3)
    }

    // MARK: - Hillshade Layer ID

    @Test("Hillshade layer ID matches existing codebase naming")
    func hillshadeLayerIDMatchesExisting() {
        #expect(LayerID.hillshade.identifier == "hillshade")
    }

    @Test("Hillshade uses correct namespace")
    func hillshadeUsesCorrectNamespace() {
        #expect(LayerID.hillshade.namespace == .hillshade)
    }

    // MARK: - Base Layer IDs

    @Test("Base layer IDs use dash suffix")
    func baseLayerIDsUseDashSuffix() {
        let baseLayer = LayerID.base(for: "water")
        #expect(baseLayer.identifier == "water-base")
    }

    @Test("Base layer preserves original name in suffix")
    func baseLayerPreservesOriginalName() {
        let original = "park_outline"
        let baseLayer = LayerID.base(for: original)
        #expect(baseLayer.identifier == "\(original)-base")
    }

    @Test("Base layers use base namespace")
    func baseLayersUseBaseNamespace() {
        let baseLayer = LayerID.base(for: "anything")
        #expect(baseLayer.namespace == .base)
    }

    // MARK: - Namespace Tests

    @Test("Contour namespace raw value is 'contour'")
    func contourNamespaceRawValue() {
        #expect(LayerID.Namespace.contour.rawValue == "contour")
    }

    @Test("Hillshade namespace raw value is 'hillshade'")
    func hillshadeNamespaceRawValue() {
        #expect(LayerID.Namespace.hillshade.rawValue == "hillshade")
    }

    @Test("Base namespace raw value is 'base'")
    func baseNamespaceRawValue() {
        #expect(LayerID.Namespace.base.rawValue == "base")
    }

    // MARK: - CustomStringConvertible

    @Test("LayerID description matches identifier")
    func layerIDDescriptionMatchesIdentifier() {
        #expect(LayerID.contour.description == LayerID.contour.identifier)
        #expect(LayerID.hillshade.description == LayerID.hillshade.identifier)
        #expect(LayerID.base(for: "test").description == "test-base")
    }

    // MARK: - Hashable / Equatable

    @Test("LayerIDs are equatable")
    func layerIDsAreEquatable() {
        let layer1 = LayerID(namespace: .contour, name: "line", variant: nil)
        let layer2 = LayerID(namespace: .contour, name: "line", variant: nil)
        #expect(layer1 == layer2)
    }

    @Test("Different LayerIDs are not equal")
    func differentLayerIDsNotEqual() {
        #expect(LayerID.contour != LayerID.contourIndex)
        #expect(LayerID.contour != LayerID.hillshade)
    }

    @Test("LayerIDs can be used in sets")
    func layerIDsCanBeUsedInSets() {
        var set: Set<LayerID> = []
        set.insert(.contour)
        set.insert(.contourIndex)
        set.insert(.contour) // Duplicate

        #expect(set.count == 2)
        #expect(set.contains(.contour))
        #expect(set.contains(.contourIndex))
    }

    // MARK: - Trail Layer IDs

    @Test("Trail layer ID has correct identifier")
    func trailLayerIDHasCorrectIdentifier() {
        // Single layer for all trails (filter determines which paths appear)
        #expect(LayerID.trails.identifier == "trails")
    }

    @Test("Trails source ID has correct identifier")
    func trailsSourceIDHasCorrectIdentifier() {
        #expect(SourceID.trails.identifier == "trails")
    }
}
