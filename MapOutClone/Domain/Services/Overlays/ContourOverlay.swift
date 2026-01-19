// MapOutClone/Domain/Services/Overlays/ContourOverlay.swift
import Foundation

#if !UNIT_TESTS
    import MapLibre
    import os
#endif

/// Overlay for contour line visualization.
///
/// Provides vector tile source and three layers:
/// - contour: All contour lines
/// - contourIndex: Index contours (every 50m/100m)
/// - contourLabel: Elevation labels
struct ContourOverlay: StyleOverlay {
    let provider: ContourTileProviding

    var overlayID: String { "contours" }
    var sourceID: SourceID { .contours }
    var layerIDs: [LayerID] { [.contour, .contourIndex, .contourLabel] }
    /// JSON-defined source works correctly with proper font configuration.
    var requiresProgrammaticSource: Bool { false }

    /// Returns the vector source JSON for contour tiles.
    /// Uses TileJSON URL format (like openmaptiles) instead of direct tiles array.
    /// Direct tiles array format causes MapLibre to not properly read the source configuration.
    func sourceJSON() -> [String: Any]? {
        [
            "type": "vector",
            "url": provider.tileJSONURL,
        ]
    }

    /// Returns layer definitions for all contour layers.
    func layersJSON() -> [[String: Any]] {
        [
            contourLineLayer(),
            contourIndexLayer(),
            contourLabelLayer(),
        ]
    }

    // MARK: - Private Layer Builders

    /// Layer for regular contour lines (non-index contours, showing 10m intervals).
    private func contourLineLayer() -> [String: Any] {
        [
            "id": LayerID.contour.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "filter": [
                "all",
                [">", provider.elevationProperty, 0],
                ["!in", "nth_line", 10, 5],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 65%)",
                "line-opacity": 0.6,
                "line-width": 0.5,
            ],
        ]
    }

    /// Layer for index contour lines (every 50m/100m depending on zoom).
    private func contourIndexLayer() -> [String: Any] {
        [
            "id": LayerID.contourIndex.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "filter": [
                "all",
                [">", provider.elevationProperty, 0],
                ["in", "nth_line", 10, 5],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 50%)",
                "line-opacity": 0.8,
                "line-width": 1.0,
            ],
        ]
    }

    /// Layer for contour elevation labels.
    ///
    /// Note: No minzoom/maxzoom set on layer. The source controls data availability,
    /// and MapLibre will overzoom tiles automatically when viewing past max zoom.
    private func contourLabelLayer() -> [String: Any] {
        [
            "id": LayerID.contourLabel.identifier,
            "type": "symbol",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "filter": [
                "all",
                [">", provider.elevationProperty, 0],
                ["in", "nth_line", 10, 5],
            ],
            "layout": [
                "symbol-placement": "line",
                "text-field": ["concat", ["to-string", ["get", provider.elevationProperty]], "m"],
                "text-size": 10,
                "text-max-angle": 25,
                "text-font": ["Noto Sans Regular"], // Must match style's glyph resources
            ],
            "paint": [
                "text-color": "hsl(28, 30%, 40%)",
                "text-halo-color": "rgba(255, 255, 255, 0.8)",
                "text-halo-width": 1.5,
            ],
        ]
    }
}

// MARK: - Programmatic Source/Layer Application (DEPRECATED)

// swiftlint:disable function_body_length
#if !UNIT_TESTS
    extension ContourOverlay {
        /// Applies contour source and layers programmatically after style load.
        ///
        /// - Note: DEPRECATED. The JSON approach now works correctly when using fonts
        ///   available in the style's glyph resources (e.g., "Noto Sans Regular").
        ///   This programmatic fallback is kept for reference but should be removed.
        ///
        /// - Parameter style: The fully-loaded MLNStyle to modify.
        func applyAfterLoad(to style: MLNStyle) {
            let sourceIdentifier = SourceID.contours.identifier

            // Remove existing JSON-defined layers and source (they don't work)
            if style.source(withIdentifier: sourceIdentifier) != nil {
                // Remove layers first (they reference the source)
                for layerID in [LayerID.contour, LayerID.contourIndex, LayerID.contourLabel] {
                    if let layer = style.layer(withIdentifier: layerID.identifier) {
                        style.removeLayer(layer)
                        AppLogger.map.debug("ContourOverlay: Removed broken layer '\(layerID.identifier)'")
                    }
                }

                // Remove the source
                if let source = style.source(withIdentifier: sourceIdentifier) {
                    style.removeSource(source)
                    AppLogger.map.debug("ContourOverlay: Removed broken JSON source")
                }
            }

            // Create vector tile source with TileJSON URL
            guard let tileJSONURL = URL(string: provider.tileJSONURL) else {
                AppLogger.map.error("ContourOverlay: Invalid TileJSON URL")
                return
            }

            let source = MLNVectorTileSource(identifier: sourceIdentifier, configurationURL: tileJSONURL)
            style.addSource(source)
            AppLogger.map.notice("📍 ContourOverlay: Added programmatic source with URL: \(tileJSONURL)")

            // Add contour line layer (regular contours)
            let contourLayer = MLNLineStyleLayer(identifier: LayerID.contour.identifier, source: source)
            contourLayer.sourceLayerIdentifier = provider.sourceLayerIdentifier
            contourLayer.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                NSPredicate(format: "%K > 0", provider.elevationProperty),
                NSPredicate(format: "NOT (nth_line IN %@)", [5, 10]),
            ])
            let contourColor = UIColor(hue: 28 / 360, saturation: 0.30, brightness: 0.65, alpha: 1)
            contourLayer.lineColor = NSExpression(forConstantValue: contourColor)
            contourLayer.lineWidth = NSExpression(forConstantValue: 0.5)
            contourLayer.lineOpacity = NSExpression(forConstantValue: 0.6)
            style.addLayer(contourLayer)

            // Add index contour layer (every 50m/100m)
            let indexLayer = MLNLineStyleLayer(identifier: LayerID.contourIndex.identifier, source: source)
            indexLayer.sourceLayerIdentifier = provider.sourceLayerIdentifier
            indexLayer.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                NSPredicate(format: "%K > 0", provider.elevationProperty),
                NSPredicate(format: "nth_line IN %@", [5, 10]),
            ])
            let indexColor = UIColor(hue: 28 / 360, saturation: 0.30, brightness: 0.50, alpha: 1)
            indexLayer.lineColor = NSExpression(forConstantValue: indexColor)
            indexLayer.lineWidth = NSExpression(forConstantValue: 1.0)
            indexLayer.lineOpacity = NSExpression(forConstantValue: 0.8)
            style.addLayer(indexLayer)

            // Add label layer
            let labelLayer = MLNSymbolStyleLayer(identifier: LayerID.contourLabel.identifier, source: source)
            labelLayer.sourceLayerIdentifier = provider.sourceLayerIdentifier
            labelLayer.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                NSPredicate(format: "%K > 0", provider.elevationProperty),
                NSPredicate(format: "nth_line IN %@", [5, 10]),
            ])
            labelLayer.symbolPlacement = NSExpression(forConstantValue: NSValue(mlnSymbolPlacement: .line))
            // Use mgl_join: to concatenate elevation value with "m" suffix
            // Format: mgl_join:({keypath, "m"})
            labelLayer.text = NSExpression(
                forFunction: "mgl_join:",
                arguments: [
                    NSExpression(forAggregate: [
                        NSExpression(forKeyPath: provider.elevationProperty),
                        NSExpression(forConstantValue: "m"),
                    ]),
                ]
            )
            labelLayer.textFontSize = NSExpression(forConstantValue: 10)
            labelLayer.maximumTextAngle = NSExpression(forConstantValue: 25)
            // Use Noto Sans Regular which is commonly available in MapLibre styles
            labelLayer.textFontNames = NSExpression(forConstantValue: ["Noto Sans Regular"])
            let labelColor = UIColor(hue: 28 / 360, saturation: 0.30, brightness: 0.40, alpha: 1)
            labelLayer.textColor = NSExpression(forConstantValue: labelColor)
            labelLayer.textHaloColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.8))
            labelLayer.textHaloWidth = NSExpression(forConstantValue: 1.5)
            style.addLayer(labelLayer)

            AppLogger.map.notice("📍 ContourOverlay: Added 3 layers programmatically")
        }
    }
#endif
// swiftlint:enable function_body_length
