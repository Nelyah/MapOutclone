import MapLibre
import SwiftUI

struct MapView: UIViewRepresentable {
    func makeUIView(context _: Context) -> MLNMapView {
        let mapView = MLNMapView()

        // Use MapLibre demo tiles (OpenStreetMap-based)
        mapView.styleURL = URL(string: "https://demotiles.maplibre.org/style.json")

        // Silence deprecation warning for automaticallyAdjustsScrollViewInsets
        mapView.automaticallyAdjustsContentInset = false

        return mapView
    }

    func updateUIView(_: MLNMapView, context _: Context) {
        // Updates handled here when SwiftUI state changes
    }
}

#Preview {
    MapView()
        .edgesIgnoringSafeArea(.all)
}
