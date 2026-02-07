import Foundation

/// Logical interaction target evaluated by the shared interactivity policy.
///
/// Targets are domain-facing and intentionally independent from view technology.
enum InteractionTarget: Hashable, Sendable {
    /// Tap interactions for rendered trail features.
    case trails

    /// Tap interactions for the main map grayscale/grid overlay.
    case mapGrid

    /// Tap interactions for the dedicated download selection grid.
    case selectionGrid

    /// Extensible target namespace for future features.
    ///
    /// Unknown/custom targets must fail closed by default in policy engines.
    case custom(String)
}
