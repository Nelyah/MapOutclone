import MapLibre
import os

/// Configures additional map layers like hillshade and contour lines.
///
/// Uses the `PostLoadModifier` protocol to formalize programmatic modifications
/// that cannot be included in the style JSON file.
enum MapLayerConfigurator {
    // MARK: - Registered Modifiers

    /// All post-load modifiers to apply in order.
    ///
    /// These modifiers are applied after the style finishes loading. Each modifier
    /// documents why it cannot be included in the style JSON.
    static let modifiers: [PostLoadModifier] = [
        MBTilesSourceModifier(),
        HillshadeModifier(),
    ]

    /// Applies all registered post-load modifications to the style.
    ///
    /// This is the preferred entry point for applying style modifications.
    /// Modifiers are applied in order and each logs its actions.
    ///
    /// - Parameter style: The fully-loaded MLNStyle to modify.
    static func applyPostLoadModifications(to style: MLNStyle) {
        for modifier in modifiers {
            AppLogger.map.debug(
                "Applying \(type(of: modifier)): \(modifier.reason)"
            )
            modifier.apply(to: style)
        }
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

    /// Adds a hillshade layer using AWS Terrain Tiles.
    ///
    /// - Note: This method delegates to `HillshadeModifier`. Prefer using
    ///   `applyPostLoadModifications(to:)` which applies all modifiers.
    ///
    /// - Parameter style: The map style to add the layer to.
    static func addHillshadeLayer(to style: MLNStyle) {
        HillshadeModifier().apply(to: style)
    }

    // MARK: - Contour Lines

    /// Verifies contour layers exist in the style.
    /// Contour layers are defined in the style JSON, not added programmatically.
    /// This method logs verification info without referencing tile providers.
    /// - Parameter style: The map style to verify.
    static func verifyContourLayers(in style: MLNStyle) {
        AppLogger.map.notice("🗻 verifyContourLayers CALLED (verification only)")

        let hasSource = style.source(withIdentifier: SourceID.contours.identifier) != nil
        AppLogger.map.notice("🗻 Contour source from style JSON: \(hasSource)")

        let hasContour = style.layer(withIdentifier: LayerID.contour.identifier) != nil
        let hasIndex = style.layer(withIdentifier: LayerID.contourIndex.identifier) != nil
        let hasLabels = style.layer(withIdentifier: LayerID.contourLabel.identifier) != nil
        AppLogger.map.notice(
            "🗻 LAYER VERIFICATION: contour=\(hasContour), index=\(hasIndex), labels=\(hasLabels)"
        )

        let allLayerIDs = style.layers.map(\.identifier)
        let contourIndices = allLayerIDs.enumerated()
            .filter { $0.element.hasPrefix(LayerID.Namespace.contour.rawValue) }
            .map { "[\($0.offset)]=\($0.element)" }
            .joined(separator: ", ")
        AppLogger.map.notice("🗻 Contour layer positions: \(contourIndices.isEmpty ? "NONE FOUND" : contourIndices)")
        AppLogger.map.notice("🗻 Total layers: \(allLayerIDs.count)")
    }
}
