import MapLibre
import os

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
            if let hillshade = overlay as? HillshadeOverlay {
                AppLogger.map.debug("Applying HillshadeOverlay")
                hillshade.applyAfterLoad(to: style)
            }
        }

        // MBTiles source is always applied (not configurable)
        MBTilesSourceModifier().apply(to: style)
    }

    // MARK: - Legacy Methods (delegate to modifiers)

    /// Adds the bundled MBTiles source for zoom 0-6.
    ///
    /// - Note: This method delegates to `MBTilesSourceModifier`. Prefer using
    ///   `applyPostLoadModifications(to:)` which applies all modifiers.
    ///
    /// - Parameter style: The map style to add the source to.
    static func addBundledMBTilesLayers(to style: MLNStyle) {
        MBTilesSourceModifier().apply(to: style)
    }

    // MARK: - Contour Lines

    /// Verifies contour layers exist in the style.
    /// Contour layers are defined in the style JSON, not added programmatically.
    /// This method logs verification info without referencing tile providers.
    /// - Parameter style: The map style to verify.
    static func verifyContourLayers(in style: MLNStyle) {
        AppLogger.map.notice("🗻 ========== CONTOUR LAYER DIAGNOSTIC ==========")

        // Check source
        let sourceID = SourceID.contours.identifier
        if let source = style.source(withIdentifier: sourceID) {
            AppLogger.map.notice("🗻 SOURCE '\(sourceID)': EXISTS, type=\(type(of: source))")
            if let vectorSource = source as? MLNVectorTileSource {
                AppLogger.map.notice("🗻 SOURCE URL: \(vectorSource.configurationURL?.absoluteString ?? "nil")")
            }
        } else {
            AppLogger.map.error("🗻 SOURCE '\(sourceID)': MISSING!")
        }

        // Check each contour layer
        for layerID in [LayerID.contour, LayerID.contourIndex, LayerID.contourLabel] {
            if let layer = style.layer(withIdentifier: layerID.identifier) {
                AppLogger.map.notice("🗻 LAYER '\(layerID.identifier)': EXISTS, type=\(type(of: layer))")
                if let lineLayer = layer as? MLNLineStyleLayer {
                    AppLogger.map.notice("🗻   - lineColor: \(String(describing: lineLayer.lineColor))")
                    AppLogger.map.notice("🗻   - lineWidth: \(String(describing: lineLayer.lineWidth))")
                    AppLogger.map.notice("🗻   - lineOpacity: \(String(describing: lineLayer.lineOpacity))")
                    AppLogger.map.notice("🗻   - isVisible: \(lineLayer.isVisible)")
                    let minZ = lineLayer.minimumZoomLevel
                    let maxZ = lineLayer.maximumZoomLevel
                    AppLogger.map.notice("🗻   - minZoom: \(minZ), maxZoom: \(maxZ)")
                }
                if let symbolLayer = layer as? MLNSymbolStyleLayer {
                    AppLogger.map.notice("🗻   - textColor: \(String(describing: symbolLayer.textColor))")
                    AppLogger.map.notice("🗻   - isVisible: \(symbolLayer.isVisible)")
                }
            } else {
                AppLogger.map.error("🗻 LAYER '\(layerID.identifier)': MISSING!")
            }
        }

        // List all layers
        let allLayerIDs = style.layers.map(\.identifier)
        AppLogger.map.notice("🗻 ALL LAYERS (\(allLayerIDs.count)): \(allLayerIDs.joined(separator: ", "))")
        AppLogger.map.notice("🗻 ========== END DIAGNOSTIC ==========")
    }
}
