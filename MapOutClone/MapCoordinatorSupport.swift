import MapLibre

/// Shared helper logic for `MLNMapView` coordinators used by map representables.
enum MapCoordinatorSupport {
    /// Returns whether style reload is required based on style/configuration changes.
    ///
    /// - Parameters:
    ///   - currentStyle: Coordinator's currently applied style.
    ///   - currentLayerConfiguration: Coordinator's currently applied layer configuration.
    ///   - styleManager: Style manager with latest desired values.
    /// - Returns: `true` when style or layer configuration changed.
    static func shouldReloadStyle(
        currentStyle: MapStyle,
        currentLayerConfiguration: MapLayerConfiguration,
        styleManager: MapStyleManager
    ) -> Bool {
        currentStyle != styleManager.currentStyle ||
            currentLayerConfiguration != styleManager.layerConfiguration
    }

    /// Reloads map style when completed-region count increases.
    ///
    /// - Parameters:
    ///   - tracker: Mutable tracker storing previous completed-region count.
    ///   - mapView: Map view whose style may be reloaded.
    ///   - newCompletedRegionsCount: Latest completed-region count.
    /// - Returns: `true` when reload was triggered.
    static func reloadStyleIfCompletedRegionsIncreased(
        tracker: inout CompletedRegionRefreshTracker,
        on mapView: MLNMapView,
        newCompletedRegionsCount: Int
    ) -> Bool {
        guard tracker.shouldReloadStyle(for: newCompletedRegionsCount) else {
            return false
        }

        mapView.reloadStyle(nil)
        return true
    }

    /// Applies shared post-load style configuration hooks.
    ///
    /// - Parameters:
    ///   - style: Loaded style instance.
    ///   - configuration: Current layer configuration.
    ///   - contourProvider: Contour source provider for runtime overlays.
    static func applyPostLoadStyleConfiguration(
        to style: MLNStyle,
        configuration: MapLayerConfiguration,
        contourProvider: ContourTileProviding = ThunderforestContourProvider()
    ) {
        MapLayerConfigurator.applyPostLoadModifications(
            to: style,
            configuration: configuration,
            contourProvider: contourProvider
        )
        MapLayerConfigurator.verifyContourLayers(in: style)
    }
}

/// Tracks completed-region counts and determines whether style refresh is needed.
///
/// Shared between map coordinators so style-reload policy remains consistent.
struct CompletedRegionRefreshTracker {
    /// Last observed number of completed regions.
    var completedRegionsCount: Int = 0

    /// Updates internal count and reports whether style should be reloaded.
    ///
    /// - Parameter newCompletedRegionsCount: Newly observed completed region count.
    /// - Returns: `true` when count increased and style should reload.
    mutating func shouldReloadStyle(for newCompletedRegionsCount: Int) -> Bool {
        let previousCount = completedRegionsCount
        completedRegionsCount = newCompletedRegionsCount
        return newCompletedRegionsCount > previousCount
    }
}
