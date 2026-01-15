import MapLibre
import os
import UIKit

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
    /// Contour layers are now defined in the style JSON (OfflineStyleLoader), not added programmatically.
    /// This method just logs verification info.
    /// - Parameters:
    ///   - style: The map style to verify.
    ///   - provider: The contour tile provider configuration (for logging).
    static func addContourLayers(to style: MLNStyle, using provider: ContourTileProviding) {
        AppLogger.map.notice("🗻 addContourLayers CALLED (verification only)")

        // Debug: Show all offline packs and their style URLs
        if let packs = MLNOfflineStorage.shared.packs {
            AppLogger.map.notice("🗻 OFFLINE PACKS: \(packs.count) total")
            for (index, pack) in packs.enumerated() {
                if let region = pack.region as? MLNTilePyramidOfflineRegion {
                    let progress = pack.progress
                    AppLogger.map.notice(
                        "🗻 Pack[\(index)]: zoom \(Int(region.minimumZoomLevel))-\(Int(region.maximumZoomLevel)), style: \(region.styleURL.lastPathComponent), resources: \(progress.countOfResourcesCompleted)/\(progress.countOfResourcesExpected)"
                    )
                }
            }
        } else {
            AppLogger.map.notice("🗻 OFFLINE PACKS: none")
        }

        // Log current display style URL for comparison
        if let currentStyleURL = OfflineStyleLoader.offlineStyleURL() {
            AppLogger.map.notice("🗻 CURRENT DISPLAY STYLE: \(currentStyleURL.lastPathComponent)")
        }

        // Log the tile URL template (mask API key for security)
        let maskedURL = provider.tileURLTemplate.replacingOccurrences(
            of: "key=[^&]+",
            with: "key=***MASKED***",
            options: .regularExpression
        )
        AppLogger.map.notice("🗻 Contour tile URL template: \(maskedURL)")
        AppLogger.map.notice(
            "🗻 Contour config: minZoom=\(provider.minZoom), maxZoom=\(provider.maxZoom), sourceLayer=\(provider.sourceLayerIdentifier), elevProp=\(provider.elevationProperty)"
        )

        // Verify source exists (from style JSON)
        let hasSource = style.source(withIdentifier: SourceID.contours.identifier) != nil
        AppLogger.map.notice("🗻 Contour source from style JSON: \(hasSource)")

        // Verify layers exist (from style JSON) using LayerID for type safety
        let hasContour = style.layer(withIdentifier: LayerID.contour.identifier) != nil
        let hasIndex = style.layer(withIdentifier: LayerID.contourIndex.identifier) != nil
        let hasLabels = style.layer(withIdentifier: LayerID.contourLabel.identifier) != nil
        AppLogger.map.notice(
            "🗻 LAYER VERIFICATION: contour=\(hasContour), index=\(hasIndex), labels=\(hasLabels)"
        )

        // Log layer positions using LayerID namespace prefix
        let allLayerIDs = style.layers.map(\.identifier)
        let contourIndices = allLayerIDs.enumerated()
            .filter { $0.element.hasPrefix(LayerID.Namespace.contour.rawValue) }
            .map { "[\($0.offset)]=\($0.element)" }
            .joined(separator: ", ")
        AppLogger.map.notice("🗻 Contour layer positions: \(contourIndices.isEmpty ? "NONE FOUND" : contourIndices)")
        AppLogger.map.notice("🗻 Total layers: \(allLayerIDs.count)")

        // Log all sources for debugging
        let allSources = style.sources.map(\.identifier)
        AppLogger.map.notice("🗻 All sources: \(allSources.joined(separator: ", "))")

        // Log last 10 layer IDs to see if contours are at the end
        let lastLayers = allLayerIDs.suffix(10)
        AppLogger.map.notice("🗻 Last 10 layers: \(lastLayers.joined(separator: ", "))")
    }
}
