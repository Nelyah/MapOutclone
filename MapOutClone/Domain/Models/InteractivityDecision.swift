import Foundation

/// Render-gate strategy required after a domain eligibility decision.
///
/// Render-gates are evaluated in presentation adapters and may use platform APIs.
enum RenderGate: Equatable, Sendable {
    /// No additional render check required.
    case none

    /// Require rendered features for the listed style layers at tap-time.
    case visibleFeatures(layerIDs: [LayerID])

    /// Require visible/tappable grid-cell confirmation at tap-time.
    case visibleGridCells
}

/// Interactivity decision containing both domain eligibility and render-gate rule.
struct InteractivityDecision: Equatable, Sendable {
    /// Domain eligibility result.
    let isInteractable: Bool

    /// Presentation-layer render-gate requirement.
    let renderGate: RenderGate
}
