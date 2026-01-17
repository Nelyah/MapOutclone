// MapOutClone/Domain/Services/OverlayRegistry.swift
import Foundation

/// Central registry of all available style overlays.
///
/// Use this registry to get overlay instances instead of instantiating them directly.
/// This provides a single source of truth for which overlays exist and how to create them.
enum OverlayRegistry {
    /// Returns all overlays the app supports.
    ///
    /// - Parameter contourProvider: The contour tile provider configuration.
    /// - Returns: Array of all overlay instances.
    static func allOverlays(contourProvider: ContourTileProviding) -> [StyleOverlay] {
        [
            ContourOverlay(provider: contourProvider),
            HillshadeOverlay(),
        ]
    }

    /// Returns overlays that contribute JSON to style files.
    ///
    /// Excludes overlays that are purely programmatic (like hillshade).
    ///
    /// - Parameter contourProvider: The contour tile provider configuration.
    /// - Returns: Array of overlays that have JSON contributions.
    static func jsonOverlays(contourProvider: ContourTileProviding) -> [StyleOverlay] {
        allOverlays(contourProvider: contourProvider).filter { overlay in
            overlay.sourceJSON() != nil || !overlay.layersJSON().isEmpty
        }
    }

    /// Returns overlays that require programmatic application after style load.
    ///
    /// - Parameter contourProvider: The contour tile provider configuration.
    /// - Returns: Array of overlays requiring programmatic source creation.
    static func programmaticOverlays(contourProvider: ContourTileProviding) -> [StyleOverlay] {
        allOverlays(contourProvider: contourProvider).filter(\.requiresProgrammaticSource)
    }
}
