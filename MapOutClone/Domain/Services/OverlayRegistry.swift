// MapOutClone/Domain/Services/OverlayRegistry.swift
import Foundation

/// Central registry of all available style overlays.
///
/// Use this registry to get overlay instances instead of instantiating them directly.
/// This provides a single source of truth for which overlays exist and how to create them.
enum OverlayRegistry {
    /// Returns all overlays the app supports.
    ///
    /// - Parameters:
    ///   - contourProvider: The contour tile provider configuration.
    ///   - trailProvider: Provider for trail tile data (defaults to OpenFreeMap).
    ///   - configuration: Layer configuration controlling which filters are active.
    /// - Returns: Array of all overlay instances.
    static func allOverlays(
        contourProvider: ContourTileProviding,
        trailProvider: TrailTileProviding = OpenFreeMapTrailProvider(),
        configuration: MapLayerConfiguration = MapLayerConfiguration()
    ) -> [StyleOverlay] {
        [
            ContourOverlay(provider: contourProvider),
            HillshadeOverlay(),
            TrailsOverlay(provider: trailProvider, configuration: configuration),
        ]
    }

    /// Returns overlays that contribute JSON to style files.
    ///
    /// Excludes overlays that are purely programmatic (like hillshade).
    ///
    /// - Parameters:
    ///   - contourProvider: The contour tile provider configuration.
    ///   - trailProvider: Provider for trail tile data (defaults to OpenFreeMap).
    ///   - configuration: Layer configuration controlling which filters are active.
    /// - Returns: Array of overlays that have JSON contributions.
    static func jsonOverlays(
        contourProvider: ContourTileProviding,
        trailProvider: TrailTileProviding = OpenFreeMapTrailProvider(),
        configuration: MapLayerConfiguration = MapLayerConfiguration()
    ) -> [StyleOverlay] {
        allOverlays(
            contourProvider: contourProvider,
            trailProvider: trailProvider,
            configuration: configuration
        ).filter { overlay in
            overlay.sourceJSON() != nil || !overlay.layersJSON().isEmpty
        }
    }

    /// Returns overlays that require programmatic application after style load.
    ///
    /// - Parameters:
    ///   - contourProvider: The contour tile provider configuration.
    ///   - trailProvider: Provider for trail tile data (defaults to OpenFreeMap).
    ///   - configuration: Layer configuration controlling which filters are active.
    /// - Returns: Array of overlays requiring programmatic source creation.
    static func programmaticOverlays(
        contourProvider: ContourTileProviding,
        trailProvider: TrailTileProviding = OpenFreeMapTrailProvider(),
        configuration: MapLayerConfiguration = MapLayerConfiguration()
    ) -> [StyleOverlay] {
        allOverlays(
            contourProvider: contourProvider,
            trailProvider: trailProvider,
            configuration: configuration
        ).filter(\.requiresProgrammaticSource)
    }
}
