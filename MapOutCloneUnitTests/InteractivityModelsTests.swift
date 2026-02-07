import CoreLocation
import Testing

@Suite("Interactivity Models Tests")
struct InteractivityModelsTests {
    /// Verifies unknown/custom targets preserve their opaque identifier.
    @Test("Custom interaction target preserves identifier")
    func customInteractionTargetPreservesIdentifier() {
        let target = InteractionTarget.custom("future.poi")

        guard case let .custom(identifier) = target else {
            Issue.record("Expected custom interaction target")
            return
        }

        #expect(identifier == "future.poi")
    }

    /// Verifies `InteractivityDecision` stores interactability and render gate together.
    @Test("Interactivity decision stores render gate and boolean")
    func interactivityDecisionStoresRenderGateAndBoolean() {
        let decision = InteractivityDecision(
            isInteractable: true,
            renderGate: .visibleFeatures(layerIDs: [.trails])
        )

        #expect(decision.isInteractable)
        #expect(decision.renderGate == .visibleFeatures(layerIDs: [.trails]))
    }
}
