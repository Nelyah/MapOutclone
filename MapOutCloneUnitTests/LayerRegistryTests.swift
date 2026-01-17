import Testing

@Suite("LayerRegistry Tests")
struct LayerRegistryTests {
    // MARK: - LayerOrigin

    /// Verifies that the style JSON origin maps to the expected description string.
    @Test("LayerOrigin styleJSON has expected description")
    func styleJSONDescription() {
        #expect(LayerRegistry.LayerOrigin.styleJSON.description == "Style JSON")
    }

    /// Verifies programmatic origin descriptions include the provided reason text.
    @Test("LayerOrigin programmatic includes reason")
    func programmaticDescriptionIncludesReason() {
        let origin = LayerRegistry.LayerOrigin.programmatic(reason: "Requires DEM")
        #expect(origin.description.contains("Programmatic"))
        #expect(origin.description.contains("Requires DEM"))
    }

    // MARK: - Expected Layers

    /// Verifies the registry includes all contour layer identifiers.
    @Test("Expected layers include contour layers")
    func expectedLayersIncludeContours() {
        let expectedIDs = LayerRegistry.expectedLayers.map(\.layerID)
        #expect(expectedIDs.contains(.contour))
        #expect(expectedIDs.contains(.contourIndex))
        #expect(expectedIDs.contains(.contourLabel))
    }

    /// Verifies the registry count matches the known expected layer set.
    @Test("Expected layer count matches registry")
    func expectedLayerCountMatchesRegistry() {
        #expect(LayerRegistry.expectedLayers.count == 4)
    }

    /// Verifies contour layers are declared as style JSON layers.
    @Test("Expected contour layers are style JSON layers")
    func expectedContourLayersAreStyleJSON() {
        let contourEntries = LayerRegistry.expectedLayers.filter { $0.layerID.namespace == .contour }
        for entry in contourEntries {
            if case .styleJSON = entry.origin {
                #expect(true)
            } else {
                Issue.record("Contour layer \(entry.layerID.identifier) should be style JSON")
            }
        }
    }

    /// Verifies the hillshade layer is marked as programmatic.
    @Test("Expected hillshade layer is programmatic")
    func expectedHillshadeLayerIsProgrammatic() {
        let hillshade = LayerRegistry.expectedLayers.first { $0.layerID == .hillshade }
        guard let hillshade else {
            Issue.record("Hillshade layer missing from registry")
            return
        }
        if case .programmatic = hillshade.origin {
            #expect(true)
        } else {
            Issue.record("Hillshade layer should be programmatic")
        }
    }

    /// Verifies contour entries use the contours source identifier.
    @Test("Expected contour source IDs match contours")
    func expectedContourSourceIDsMatchContours() {
        let contourEntries = LayerRegistry.expectedLayers.filter { $0.layerID.namespace == .contour }
        for entry in contourEntries {
            #expect(entry.sourceID == "contours")
        }
    }

    /// Verifies LayerEntry stores values from its initializer.
    @Test("LayerEntry initializer stores inputs")
    func layerEntryInitializerStoresInputs() {
        let entry = LayerRegistry.LayerEntry(
            layerID: .contour,
            origin: .styleJSON,
            sourceID: "contours"
        )
        #expect(entry.layerID == .contour)
        #expect(entry.sourceID == "contours")
        if case .styleJSON = entry.origin {
            #expect(true)
        } else {
            Issue.record("Expected styleJSON origin")
        }
    }
}
