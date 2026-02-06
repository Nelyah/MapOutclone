// MapOutClone/Domain/Services/Overlays/HillshadeOverlay.swift
import Foundation

#if !UNIT_TESTS
    import MapLibre
    import UIKit
#endif

/// Overlay for hillshade terrain visualization.
///
/// This overlay requires programmatic source creation because MapLibre's
/// `MLNRasterDEMSource` needs the Terrarium encoding type set, which cannot
/// be specified in JSON.
struct HillshadeOverlay: StyleOverlay {
    /// AWS Terrain Tiles URL template (Terrarium encoding).
    static let tileURLTemplate =
        "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"

    var overlayID: String { "hillshade" }
    var sourceID: SourceID { .terrainDEM }
    var layerIDs: [LayerID] { [.hillshade] }
    var requiresProgrammaticSource: Bool { true }

    /// Returns nil because the source must be created programmatically.
    ///
    /// MapLibre requires programmatic creation of `MLNRasterDEMSource` with
    /// the specific encoding type (Terrarium).
    func sourceJSON() -> [String: Any]? {
        nil
    }

    /// Returns an empty array because layers must be added programmatically.
    ///
    /// The hillshade layer requires the programmatically created DEM source
    /// reference.
    func layersJSON() -> [[String: Any]] {
        []
    }

    #if !UNIT_TESTS
        /// Applies the hillshade source and layer programmatically.
        ///
        /// Creates `MLNRasterDEMSource` with Terrarium encoding and inserts
        /// the hillshade layer below the first symbol layer.
        ///
        /// - Parameter style: The MapLibre style to modify.
        func applyAfterLoad(to style: MLNStyle) {
            // Idempotent: skip if already added
            guard style.source(withIdentifier: SourceID.terrainDEM.identifier) == nil else {
                return
            }

            // Create DEM source
            let demSource = MLNRasterDEMSource(
                identifier: SourceID.terrainDEM.identifier,
                tileURLTemplates: [Self.tileURLTemplate],
                options: [
                    .tileSize: 256,
                    .maximumZoomLevel: 14,
                    .demEncoding: NSNumber(value: MLNDEMEncoding.terrarium.rawValue),
                ]
            )
            style.addSource(demSource)

            // Create hillshade layer
            let hillshade = MLNHillshadeStyleLayer(
                identifier: LayerID.hillshade.identifier,
                source: demSource
            )
            hillshade.hillshadeExaggeration = NSExpression(forConstantValue: 0.3)
            hillshade.hillshadeIlluminationDirection = NSExpression(forConstantValue: 315)
            hillshade.hillshadeShadowColor = NSExpression(
                forConstantValue: UIColor.black.withAlphaComponent(0.3)
            )
            hillshade.hillshadeHighlightColor = NSExpression(
                forConstantValue: UIColor.white.withAlphaComponent(0.3)
            )

            // Insert below first symbol layer
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(hillshade, below: firstSymbol)
            } else {
                style.addLayer(hillshade)
            }
        }
    #endif
}

#if !UNIT_TESTS
    extension HillshadeOverlay: MapStyleRuntimeApplying {}
#endif
