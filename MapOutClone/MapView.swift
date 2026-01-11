import MapLibre
import SwiftUI

struct MapView: UIViewRepresentable {
    @Bindable var styleManager: MapStyleManager

    func makeCoordinator() -> Coordinator {
        Coordinator(styleManager: styleManager)
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView()
        mapView.delegate = context.coordinator
        mapView.automaticallyAdjustsContentInset = false

        // Set initial camera to a reasonable location
        mapView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 8, animated: false)

        configureMapView(mapView)

        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Check if style needs to change
        if context.coordinator.currentStyle != styleManager.currentStyle {
            context.coordinator.currentStyle = styleManager.currentStyle
            configureMapView(mapView)
        }
    }

    private func configureMapView(_ mapView: MLNMapView) {
        let style = styleManager.currentStyle

        if let styleURL = style.styleURL {
            // Vector style - use style JSON URL directly
            mapView.styleURL = styleURL
        } else if let tileURLTemplate = style.tileURL {
            // Raster tiles - create style JSON with raster source
            let rasterStyleJSON = createRasterStyleJSON(tileURLTemplate: tileURLTemplate)
            if let data = rasterStyleJSON.data(using: .utf8),
               let styleURL = saveStyleToTemporaryFile(data: data)
            {
                mapView.styleURL = styleURL
            }
        }
    }

    private func createRasterStyleJSON(tileURLTemplate: String) -> String {
        """
        {
            "version": 8,
            "name": "OpenTopoMap",
            "sources": {
                "opentopomap": {
                    "type": "raster",
                    "tiles": ["\(tileURLTemplate)"],
                    "tileSize": 256,
                    "minzoom": 0,
                    "maxzoom": 17
                }
            },
            "layers": [
                {
                    "id": "opentopomap-layer",
                    "type": "raster",
                    "source": "opentopomap",
                    "minzoom": 0,
                    "maxzoom": 22
                }
            ]
        }
        """
    }

    private func saveStyleToTemporaryFile(data: Data) -> URL? {
        let tempDir = FileManager.default.temporaryDirectory
        let styleURL = tempDir.appendingPathComponent("raster_style.json")
        do {
            try data.write(to: styleURL, options: .atomic)
            return styleURL
        } catch {
            print("Failed to write style file: \(error)")
            return nil
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        var currentStyle: MapStyle
        private let styleManager: MapStyleManager

        init(styleManager: MapStyleManager) {
            self.styleManager = styleManager
            currentStyle = styleManager.currentStyle
            super.init()
        }

        func mapView(_: MLNMapView, didFinishLoading _: MLNStyle) {
            // Style loaded successfully
        }

        func mapViewDidFailLoadingMap(_: MLNMapView, withError error: any Error) {
            print("Map failed to load: \(error.localizedDescription)")
        }
    }
}

#Preview {
    MapView(styleManager: MapStyleManager())
        .edgesIgnoringSafeArea(.all)
}
