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
            "minzoom": MapConfig.contourLineDisplayMinZoom,
            "filter": [
                "!",
                ["in", ["%", ["get", provider.elevationProperty], 100], 0, 50],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 65%)",
                "line-opacity": 0.6,
                "line-width": 0.6,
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
            "minzoom": MapConfig.contourLineDisplayMinZoom,
            "filter": [
                "any",
                // Check for values ending in 00 or 50: 850, 900, 950, 1000, 1050, etc.
                ["in", ["%", ["get", provider.elevationProperty], 100], 0, 50],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 45%)",
                "line-opacity": 0.9,
                "line-width": 1.5,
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
            "minzoom": MapConfig.contourLabelDisplayMinZoom,
            "filter": [
                "in", ["%", ["get", provider.elevationProperty], 100], 0, 50,
            ],
            "layout": [
                "symbol-placement": "line",
                "text-field": ["concat", ["to-string", ["get", provider.elevationProperty]], "m"],
                "text-size": 11,
                "text-max-angle": 25,
                "text-font": ["Noto Sans Regular"],
                "symbol-spacing": 350,
            ],
            "paint": [
                "text-color": "hsl(28, 30%, 35%)",
                "text-halo-color": "rgba(255, 255, 255, 0.9)",
                "text-halo-width": 2,
            ],
        ]
    }
}
