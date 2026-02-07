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
    /// Uses data-driven styling to make 50m interval lines bold (1.5px vs 0.8px).
    private func contourLineLayer() -> [String: Any] {
        [
            "id": LayerID.contour.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": MapConfig.contourLineDisplayMinZoom,
            "paint": [
                "line-color": "hsl(28, 30%, 60%)",
                "line-opacity": 0.7,
                "line-width": [
                    "case",
                    ["==", ["%", ["get", provider.elevationProperty], 50], 0],
                    1.5, // Bold for 50m intervals
                    0.8, // Thin for 10m intervals
                ],
            ],
        ]
    }

    /// Layer for index contour lines (every 50m/100m depending on zoom).
    private func contourIndexLayer() -> [String: Any] {
        // Disabled - modulo filter not working, all contours shown via contourLineLayer
        [
            "id": LayerID.contourIndex.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": 99,
            "paint": [:],
        ]
    }

    /// Layer for contour elevation labels.
    /// Uses data-driven styling to show labels ONLY on 50m interval lines.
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
            "layout": [
                "symbol-placement": "line",
                "text-field": ["concat", ["to-string", ["get", provider.elevationProperty]], "m"],
                "text-size": 10,
                "text-max-angle": 25,
                "text-font": ["Noto Sans Regular"],
                "symbol-spacing": 400, // Control density via spacing
            ],
            "paint": [
                "text-color": "hsl(28, 30%, 40%)",
                "text-halo-color": "rgba(255, 255, 255, 0.9)",
                "text-halo-width": 2,
                "text-opacity": [
                    "case",
                    ["==", ["%", ["get", provider.elevationProperty], 50], 0],
                    1.0, // Visible for 50m intervals
                    0.0, // Hidden for 10m intervals
                ],
            ],
        ]
    }
}
