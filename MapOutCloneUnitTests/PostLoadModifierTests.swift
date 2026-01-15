import Testing

@Suite("PostLoadModifier Tests")
struct PostLoadModifierTests {
    // MARK: - MBTilesSourceModifier

    @Test("MBTilesSourceModifier has documented reason")
    func mbtilesModifierHasReason() {
        let modifier = MBTilesSourceModifier()
        #expect(!modifier.reason.isEmpty)
        #expect(modifier.reason.contains("mbtiles://"))
    }

    @Test("MBTilesSourceModifier affects no layers (source only)")
    func mbtilesModifierAffectsNoLayers() {
        let modifier = MBTilesSourceModifier()
        #expect(modifier.affectedLayers.isEmpty)
    }

    // MARK: - HillshadeModifier

    @Test("HillshadeModifier has documented reason")
    func hillshadeModifierHasReason() {
        let modifier = HillshadeModifier()
        #expect(!modifier.reason.isEmpty)
        #expect(modifier.reason.lowercased().contains("dem") || modifier.reason.contains("Terrarium"))
    }

    @Test("HillshadeModifier affects hillshade layer")
    func hillshadeModifierAffectsHillshadeLayer() {
        let modifier = HillshadeModifier()
        #expect(modifier.affectedLayers.count == 1)
        #expect(modifier.affectedLayers.first == .hillshade)
    }

    // MARK: - All Modifiers

    @Test("All modifiers have non-empty reasons")
    func allModifiersHaveReasons() {
        let modifiers: [PostLoadModifier] = [
            MBTilesSourceModifier(),
            HillshadeModifier(),
        ]

        for modifier in modifiers {
            #expect(!modifier.reason.isEmpty, "Modifier \(type(of: modifier)) has empty reason")
        }
    }

    @Test("Modifier reasons explain why JSON is not possible")
    func modifierReasonsExplainConstraints() {
        let mbtilesModifier = MBTilesSourceModifier()
        // Should mention mbtiles URL limitation
        #expect(
            mbtilesModifier.reason.lowercased().contains("mbtiles") ||
                mbtilesModifier.reason.lowercased().contains("url") ||
                mbtilesModifier.reason.lowercased().contains("download")
        )

        let hillshadeModifier = HillshadeModifier()
        // Should mention programmatic requirement
        #expect(
            hillshadeModifier.reason.lowercased().contains("programmatic") ||
                hillshadeModifier.reason.lowercased().contains("creation") ||
                hillshadeModifier.reason.lowercased().contains("encoding")
        )
    }

    @Test("Affected layers use LayerID type")
    func affectedLayersUseLayerIDType() {
        let hillshadeModifier = HillshadeModifier()

        for layerID in hillshadeModifier.affectedLayers {
            // Verify LayerID properties are accessible
            #expect(!layerID.identifier.isEmpty)
            #expect(layerID.namespace == .hillshade || layerID.namespace == .contour || layerID.namespace == .base)
        }
    }
}
