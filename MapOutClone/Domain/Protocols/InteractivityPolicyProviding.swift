import Foundation

/// Contract for domain-level interactivity policy evaluation.
///
/// Implementations determine whether a target is interactable from canonical
/// state and declare which presentation render-gate is required.
protocol InteractivityPolicyProviding {
    /// Evaluates a decision for the given interaction target and state snapshot.
    ///
    /// - Parameters:
    ///   - target: Target being evaluated.
    ///   - state: Canonical interactivity state.
    /// - Returns: Eligibility plus render-gate metadata.
    func decision(for target: InteractionTarget, state: InteractivityState) -> InteractivityDecision
}
