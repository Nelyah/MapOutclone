import CoreLocation
import MapLibre
import UIKit

/// Trail highlighting functionality for MapView.Coordinator.
extension MapView.Coordinator {
    // MARK: - Trail Highlighting

    /// Updates or removes the trail highlight layer based on selection state.
    ///
    /// - Parameters:
    ///   - trail: The trail to highlight, or nil to remove highlight.
    ///   - mapView: The map view to update.
    func updateTrailHighlight(_ trail: CachedTrail?, on mapView: MLNMapView) {
        guard let style = mapView.style else { return }

        let sourceID = "trail-highlight-source"
        let layerID = "trail-highlight-layer"

        // Remove existing highlight if present
        if let existingLayer = style.layer(withIdentifier: layerID) {
            style.removeLayer(existingLayer)
        }
        if let existingSource = style.source(withIdentifier: sourceID) {
            style.removeSource(existingSource)
        }

        // Add new highlight if trail is selected
        if let trail {
            // Convert trail geometry to CLLocationCoordinate2D array
            let coordinates = trail.geometry.map(\.clLocation)
            let polyline = MLNPolyline(coordinates: coordinates, count: UInt(coordinates.count))

            // Create source and layer
            let source = MLNShapeSource(identifier: sourceID, shape: polyline, options: nil)
            style.addSource(source)

            let layer = MLNLineStyleLayer(identifier: layerID, source: source)
            layer.lineColor = NSExpression(forConstantValue: UIColor.systemBlue)
            layer.lineWidth = NSExpression(forConstantValue: 4)
            layer.lineOpacity = NSExpression(forConstantValue: 0.8)

            // Add layer on top of other layers
            style.addLayer(layer)
        }

        // Update stored state
        selectedTrail = trail
    }
}
