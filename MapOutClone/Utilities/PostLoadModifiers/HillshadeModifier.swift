import Foundation

#if !UNIT_TESTS
    import MapLibre
    import UIKit
#endif

/// Adds a hillshade layer using AWS Terrain Tiles.
///
/// This modifier creates a DEM (Digital Elevation Model) source from AWS Terrain Tiles
/// and adds a hillshade visualization layer. It cannot be included in the style JSON
/// because MapLibre requires programmatic creation of `MLNRasterDEMSource` with the
/// specific encoding type (Terrarium).
///
/// The hillshade layer is inserted below the first symbol layer to ensure
/// map labels remain visible on top of the terrain visualization.
struct HillshadeModifier: PostLoadModifier {
    /// AWS Terrain Tiles URL template (Terrarium encoding).
    private static let tileURLTemplate =
        "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"

    var reason: String {
        "Requires programmatic creation of MLNRasterDEMSource with Terrarium encoding type"
    }

    var affectedLayers: [LayerID] {
        [.hillshade]
    }

    #if !UNIT_TESTS
        func apply(to style: MLNStyle) {
            // Idempotent: skip if already added
            guard style.source(withIdentifier: SourceID.terrainDEM.identifier) == nil else {
                return
            }

            // Create DEM source using AWS Terrain Tiles (Terrarium encoding)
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

            // Insert below first symbol layer so labels stay on top
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(hillshade, below: firstSymbol)
            } else {
                style.addLayer(hillshade)
            }
        }
    #endif
}
