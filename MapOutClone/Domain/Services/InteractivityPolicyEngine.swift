import Foundation

/// Default domain interactivity policy engine.
///
/// This engine owns canonical interactivity predicates and remains independent
/// from MapLibre/UI APIs. Presentation code must apply render-gates separately.
struct InteractivityPolicyEngine: InteractivityPolicyProviding {
    /// Evaluates a policy decision for the given target.
    ///
    /// - Parameters:
    ///   - target: Target being evaluated.
    ///   - state: Canonical interactivity state.
    /// - Returns: Domain eligibility plus required render-gate.
    func decision(for target: InteractionTarget, state: InteractivityState) -> InteractivityDecision {
        switch target {
        case .trails:
            InteractivityDecision(
                isInteractable: state.layerConfiguration.anyTrailsEnabled &&
                    state.zoom >= MapConfig.trailDisplayMinZoom,
                renderGate: .none // Use proximity-only matching (OpenMapTiles lacks osm_id)
            )
        case .mapGrid:
            InteractivityDecision(
                isInteractable: !state.isInSelectionMode &&
                    GrayscaleOverlayService.shouldShowGrayscale(
                        currentZoom: state.zoom,
                        isInDownloadMode: state.isInDownloadMode,
                        grayscaleThreshold: MapConfig.grayscaleThreshold
                    ),
                renderGate: .visibleGridCells
            )
        case .selectionGrid:
            InteractivityDecision(
                isInteractable: state.isInSelectionMode,
                renderGate: .visibleGridCells
            )
        case .custom:
            InteractivityDecision(isInteractable: false, renderGate: .none)
        }
    }
}
