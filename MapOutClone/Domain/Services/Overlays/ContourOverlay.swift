// MapOutClone/Domain/Services/Overlays/ContourOverlay.swift
import Foundation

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
    var requiresProgrammaticSource: Bool { false }

    /// Returns the vector source JSON for contour tiles.
    func sourceJSON() -> [String: Any]? {
        [
            "type": "vector",
            "url": provider.tileJSONURL,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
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

    /// Layer for regular contour lines (non-index contours).
    private func contourLineLayer() -> [String: Any] {
        [
            "id": LayerID.contour.identifier,
            "type": "line",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["!", ["in", ["get", "nth_line"], ["literal", [10, 5]]]],
            ],
            "paint": [
                "line-color": "rgba(0, 0, 255, 1)",
                "line-opacity": 1.0,
                "line-width": 2.0,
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
            "minzoom": provider.minZoom,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["in", ["get", "nth_line"], ["literal", [10, 5]]],
            ],
            "paint": [
                "line-color": "hsl(28, 30%, 50%)",
                "line-opacity": 0.5,
                "line-width": 1.2,
            ],
        ]
    }

    /// Layer for contour elevation labels.
    private func contourLabelLayer() -> [String: Any] {
        [
            "id": LayerID.contourLabel.identifier,
            "type": "symbol",
            "source": SourceID.contours.identifier,
            "source-layer": provider.sourceLayerIdentifier,
            "minzoom": provider.minZoom + 1,
            "maxzoom": provider.maxZoom,
            "filter": [
                "all",
                [">", ["get", provider.elevationProperty], 0],
                ["in", ["get", "nth_line"], ["literal", [10, 5]]],
            ],
            "layout": [
                "symbol-placement": "line",
                "text-field": ["concat", ["to-string", ["get", provider.elevationProperty]], "m"],
                "text-size": 10,
                "text-max-angle": 25,
                "text-font": ["literal", ["Open Sans Regular"]],
            ],
            "paint": [
                "text-color": "hsl(28, 30%, 40%)",
                "text-halo-color": "rgba(255, 255, 255, 0.8)",
                "text-halo-width": 1.5,
            ],
        ]
    }
}
