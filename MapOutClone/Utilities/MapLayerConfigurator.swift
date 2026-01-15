import MapLibre
import os
import UIKit

/// Configures additional map layers like hillshade and contour lines.
enum MapLayerConfigurator {
    // MARK: - Bundled MBTiles (Base Tiles)

    /// Adds the bundled MBTiles source for zoom 0-6.
    /// The base layers already exist in the style JSON (from OfflineStyleLoader) - they just
    /// need this source to be available. This approach preserves the original layer predicates/filters.
    /// - Parameter style: The map style to add the source to.
    static func addBundledMBTilesLayers(to style: MLNStyle) {
        guard let config = OfflineStyleLoader.mbtilesConfig else {
            AppLogger.map.warning("📦 No bundled MBTiles available - skipping")
            return
        }

        // Skip if already added
        guard style.source(withIdentifier: config.sourceID) == nil else {
            AppLogger.map.notice("📦 MBTiles source already exists - skipping")
            return
        }

        // Create the mbtiles source - base layers in style JSON reference this
        let mbtilesSource = MLNVectorTileSource(
            identifier: config.sourceID,
            tileURLTemplates: [config.mbtilesURL.absoluteString],
            options: [
                .maximumZoomLevel: NSNumber(value: config.maxZoom),
            ]
        )
        style.addSource(mbtilesSource)

        // Count how many layers reference this source (for logging)
        let baseLayerCount = style.layers.filter { layer in
            guard let vectorLayer = layer as? MLNVectorStyleLayer else { return false }
            return vectorLayer.sourceIdentifier == config.sourceID
        }.count

        AppLogger.map.notice("📦 Added bundled MBTiles source: \(config.sourceID) (\(baseLayerCount) layers use it)")
    }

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

    /// Verifies contour layers exist in the style.
    /// Contour layers are now defined in the style JSON (OfflineStyleLoader), not added programmatically.
    /// This method just logs verification info.
    /// - Parameters:
    ///   - style: The map style to verify.
    ///   - provider: The contour tile provider configuration (for logging).
    static func addContourLayers(to style: MLNStyle, using provider: ContourTileProviding) {
        AppLogger.map.notice("🗻 addContourLayers CALLED (verification only)")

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
        let hasSource = style.source(withIdentifier: "contours") != nil
        AppLogger.map.notice("🗻 Contour source from style JSON: \(hasSource)")

        // Verify layers exist (from style JSON)
        let hasMinor = style.layer(withIdentifier: "contour-lines-minor") != nil
        let hasMajor = style.layer(withIdentifier: "contour-lines-major") != nil
        let hasLabels = style.layer(withIdentifier: "contour-labels") != nil
        AppLogger.map.notice(
            "🗻 LAYER VERIFICATION: minor=\(hasMinor), major=\(hasMajor), labels=\(hasLabels)"
        )

        // Log layer positions
        let allLayerIDs = style.layers.map(\.identifier)
        let contourIndices = allLayerIDs.enumerated()
            .filter { $0.element.hasPrefix("contour") }
            .map { "[\($0.offset)]=\($0.element)" }
            .joined(separator: ", ")
        AppLogger.map.notice("🗻 Contour layer positions: \(contourIndices)")
        AppLogger.map.notice("🗻 Total layers: \(allLayerIDs.count)")
    }
}
