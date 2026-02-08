import Testing

@Suite("Interactivity Policy Engine Tests")
struct InteractivityPolicyEngineTests {
    /// Verifies trails are only interactable at or above the shared display zoom.
    @Test("Trails require minimum display zoom")
    func trailsRequireMinimumDisplayZoom() {
        let engine = InteractivityPolicyEngine()
        let belowThresholdState = makeState(zoom: MapConfig.trailDisplayMinZoom - 0.1)
        let atThresholdState = makeState(zoom: MapConfig.trailDisplayMinZoom)

        let belowThresholdDecision = engine.decision(for: .trails, state: belowThresholdState)
        let atThresholdDecision = engine.decision(for: .trails, state: atThresholdState)

        #expect(!belowThresholdDecision.isInteractable)
        #expect(atThresholdDecision.isInteractable)
        // Trail tap detection uses proximity-only matching (OpenMapTiles lacks osm_id)
        #expect(atThresholdDecision.renderGate == .none)
    }

    /// Verifies trails are not interactable when all trail toggles are disabled.
    @Test("Trails require at least one enabled trail toggle")
    func trailsRequireEnabledTrailToggle() {
        let engine = InteractivityPolicyEngine()
        let disabledTrailsState = makeState(zoom: 16, anyTrailEnabled: false)

        let decision = engine.decision(for: .trails, state: disabledTrailsState)

        #expect(!decision.isInteractable)
    }

    /// Verifies map-grid eligibility is derived from canonical policy inputs.
    @Test("Map grid eligibility derives from policy inputs")
    func mapGridEligibilityDerivesFromPolicyInputs() {
        let engine = InteractivityPolicyEngine()
        let allowedState = makeState(
            zoom: MapConfig.grayscaleThreshold + 0.1,
            isInDownloadMode: false,
            isInSelectionMode: false
        )
        let blockedBySelectionState = makeState(
            zoom: MapConfig.grayscaleThreshold + 0.1,
            isInDownloadMode: false,
            isInSelectionMode: true
        )

        let allowedDecision = engine.decision(for: .mapGrid, state: allowedState)
        let blockedDecision = engine.decision(for: .mapGrid, state: blockedBySelectionState)

        #expect(allowedDecision.isInteractable)
        #expect(allowedDecision.renderGate == .visibleGridCells)
        #expect(!blockedDecision.isInteractable)
    }

    /// Verifies selection-grid eligibility only activates in selection mode.
    @Test("Selection grid is only interactable in selection mode")
    func selectionGridRequiresSelectionMode() {
        let engine = InteractivityPolicyEngine()
        let selectionState = makeState(isInSelectionMode: true)
        let regularState = makeState(isInSelectionMode: false)

        let selectionDecision = engine.decision(for: .selectionGrid, state: selectionState)
        let regularDecision = engine.decision(for: .selectionGrid, state: regularState)

        #expect(selectionDecision.isInteractable)
        #expect(!regularDecision.isInteractable)
    }

    /// Verifies unknown target handling is fail-closed by default.
    @Test("Custom targets default to non-interactable")
    func customTargetsDefaultToNonInteractable() {
        let engine = InteractivityPolicyEngine()
        let state = makeState()

        let decision = engine.decision(for: .custom("unknown"), state: state)

        #expect(!decision.isInteractable)
    }

    /// Creates canonical policy state for tests.
    ///
    /// - Parameters:
    ///   - zoom: Map zoom level used for policy checks.
    ///   - isInDownloadMode: Whether download mode is active.
    ///   - isInSelectionMode: Whether selection-screen mode is active.
    ///   - anyTrailEnabled: Whether at least one trail layer is enabled.
    /// - Returns: Deterministic state object for policy evaluation.
    private func makeState(
        zoom: Double = 14,
        isInDownloadMode: Bool = false,
        isInSelectionMode: Bool = false,
        anyTrailEnabled: Bool = true
    ) -> InteractivityState {
        var configuration = MapLayerConfiguration()
        configuration.hikingTrailsEnabled = anyTrailEnabled
        configuration.cyclingTrailsEnabled = false
        configuration.horseTrailsEnabled = false
        configuration.skiTrailsEnabled = false

        return InteractivityState(
            zoom: zoom,
            isInDownloadMode: isInDownloadMode,
            isInSelectionMode: isInSelectionMode,
            layerConfiguration: configuration,
            visibleBounds: nil,
            downloadedRegions: [],
            currentStyle: .standard
        )
    }
}
