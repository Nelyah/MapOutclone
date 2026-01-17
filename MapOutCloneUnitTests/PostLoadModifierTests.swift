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

    // MARK: - All Modifiers

    @Test("MBTilesSourceModifier reason explains why JSON is not possible")
    func mbtilesModifierReasonExplainsConstraints() {
        let mbtilesModifier = MBTilesSourceModifier()
        // Should mention mbtiles URL limitation
        #expect(
            mbtilesModifier.reason.lowercased().contains("mbtiles") ||
                mbtilesModifier.reason.lowercased().contains("url") ||
                mbtilesModifier.reason.lowercased().contains("download")
        )
    }
}
