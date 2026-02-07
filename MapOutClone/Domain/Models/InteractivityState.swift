import Foundation

/// Canonical state used to evaluate interactability at tap/evaluation time.
///
/// This state intentionally excludes view-derived booleans such as
/// "is trail visible" to prevent drift between render and interaction logic.
struct InteractivityState: Sendable {
    /// Current map zoom level.
    let zoom: Double

    /// Whether main map download mode is active.
    let isInDownloadMode: Bool

    /// Whether the user is in selection-screen mode.
    let isInSelectionMode: Bool

    /// Current layer visibility/toggle configuration.
    let layerConfiguration: MapLayerConfiguration

    /// Current visible map bounds if available.
    let visibleBounds: CoordinateBounds?

    /// Snapshot of offline regions.
    let downloadedRegions: [OfflineRegion]

    /// Current map style context.
    let currentStyle: MapStyle
}
