import MapLibre
import UIKit

/// Configures additional map layers like hillshade and contour lines.
enum MapLayerConfigurator {
    // MARK: - Hillshade

    /// Adds a hillshade layer using AWS Terrain Tiles.
    static func addHillshadeLayer(to style: MLNStyle) {
        // Skip if hillshade already exists (e.g., from style reload)
        guard style.source(withIdentifier: "terrain-dem") == nil else { return }

        // Create DEM source using AWS Terrain Tiles (Terrarium encoding)
        let demSource = MLNRasterDEMSource(
            identifier: "terrain-dem",
            tileURLTemplates: ["https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"],
            options: [
                .tileSize: 256,
                .maximumZoomLevel: 14,
                .demEncoding: NSNumber(value: MLNDEMEncoding.terrarium.rawValue),
            ]
        )
        style.addSource(demSource)

        // Create hillshade layer
        let hillshade = MLNHillshadeStyleLayer(identifier: "hillshade", source: demSource)
        hillshade.hillshadeExaggeration = NSExpression(forConstantValue: 0.3)
        hillshade.hillshadeIlluminationDirection = NSExpression(forConstantValue: 315)
        hillshade.hillshadeShadowColor = NSExpression(forConstantValue: UIColor.black.withAlphaComponent(0.3))
        hillshade.hillshadeHighlightColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.3))

        // Insert below first symbol layer so labels stay on top
        if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
            style.insertLayer(hillshade, below: firstSymbol)
        } else {
            style.addLayer(hillshade)
        }
    }

    // MARK: - Contour Lines

    /// Adds contour lines from Thunderforest vector tiles.
    static func addContourLayers(to style: MLNStyle) {
        // Skip if already added
        guard style.source(withIdentifier: "contours") == nil else { return }

        // Create vector tile source for Thunderforest outdoors-v2
        let apiKey = Secrets.thunderforestAPIKey
        let baseURL = "https://a.tile.thunderforest.com/thunderforest.outdoors-v2"
        let tileURL = "\(baseURL)/{z}/{x}/{y}.vector.pbf?apikey=\(apiKey)"

        let contourSource = MLNVectorTileSource(
            identifier: "contours",
            tileURLTemplates: [tileURL],
            options: [
                .minimumZoomLevel: 9,
                .maximumZoomLevel: 14,
            ]
        )
        style.addSource(contourSource)

        // Simple contour line layer
        let contourLines = MLNLineStyleLayer(identifier: "contour-lines", source: contourSource)
        contourLines.sourceLayerIdentifier = "elevation"
        contourLines.lineColor = NSExpression(forConstantValue: UIColor.brown.withAlphaComponent(0.6))
        contourLines.lineWidth = NSExpression(forConstantValue: 0.5)

        // Insert below labels
        if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
            style.insertLayer(contourLines, below: firstSymbol)
        } else {
            style.addLayer(contourLines)
        }
    }
}
