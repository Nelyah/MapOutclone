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
            "minzoom": MapConfig.contourLineDisplayMinZoom,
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
            "minzoom": MapConfig.contourLabelDisplayMinZoom,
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
