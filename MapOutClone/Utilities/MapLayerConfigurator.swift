import MapLibre
import os

/// Infrastructure-level contract for runtime MapLibre style mutations.
///
/// Keeps MapLibre types out of the Domain layer while allowing overlays and
/// modifiers to apply post-load behavior where needed.
protocol MapStyleRuntimeApplying {
    /// Applies runtime modifications after the style has loaded.
    ///
    /// - Parameter style: Loaded MapLibre style to mutate.
    func applyAfterLoad(to style: MLNStyle)
}

/// Configures additional map layers like hillshade and contour lines.
///
/// Uses the `OverlayRegistry` to determine which programmatic overlays to apply
/// based on user configuration.
enum MapLayerConfigurator {
    /// Applies all registered post-load modifications to the style.
    ///
    /// This applies programmatic overlays (like hillshade) that cannot be
    /// included in the style JSON.
    ///
    /// - Parameters:
    ///   - style: The fully-loaded MLNStyle to modify.
    ///   - configuration: The layer visibility configuration.
    ///   - contourProvider: The contour tile provider.
    static func applyPostLoadModifications(
        to style: MLNStyle,
        configuration: MapLayerConfiguration,
        contourProvider: ContourTileProviding
    ) {
        let overlays = OverlayRegistry.programmaticOverlays(contourProvider: contourProvider)

        for overlay in overlays where configuration.isEnabled(overlay) {
            if overlay.requiresProgrammaticSource {
                AppLogger.map.debug("Applying \(overlay.overlayID) programmatic modifications")
                (overlay as? MapStyleRuntimeApplying)?.applyAfterLoad(to: style)
            }
        }

        // MBTiles source is always applied (not configurable)
        MBTilesSourceModifier().applyAfterLoad(to: style)
    }

    // MARK: - Legacy Methods (delegate to modifiers)

    /// Adds the bundled MBTiles source for zoom 0-6.
    ///
    /// - Note: This method delegates to `MBTilesSourceModifier`. Prefer using
    ///   `applyPostLoadModifications(to:)` which applies all modifiers.
    ///
    /// - Parameter style: The map style to add the source to.
    static func addBundledMBTilesLayers(to style: MLNStyle) {
        MBTilesSourceModifier().applyAfterLoad(to: style)
    }

    // MARK: - Contour Lines

    /// Verifies contour layers exist in the style.
    /// Contour layers are defined in the style JSON, not added programmatically.
    /// - Parameter style: The map style to verify.
    static func verifyContourLayers(in style: MLNStyle) {
        let sourceExists = style.source(withIdentifier: SourceID.contours.identifier) != nil
        let layerCount = [LayerID.contour, LayerID.contourIndex, LayerID.contourLabel]
            .filter { style.layer(withIdentifier: $0.identifier) != nil }
            .count

        if sourceExists, layerCount == 3 {
            AppLogger.map.debug("Contour layers verified: source and 3 layers present")
        } else {
            AppLogger.map.error(
                "Contour layers incomplete: source=\(sourceExists), layers=\(layerCount)/3"
            )
        }
    }
}
