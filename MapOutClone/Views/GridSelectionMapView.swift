import CoreLocation
import MapLibre
import SwiftUI

/// A map view for grid-based region selection.
/// Displays the map with a grid overlay where users can tap to select cells.
struct GridSelectionMapView: UIViewRepresentable {
    // MARK: - Properties

    /// Style manager - uses concrete type for consistency.
    let styleManager: MapStyleManager
    let selectionManager: GridSelectionManager
    /// Offline manager - uses concrete type to preserve @Observable tracking.
    let offlineManager: OfflineManager
    /// Factory for resolving style URLs without exposing style internals.
    let styleProviderFactory: (MapStyle) -> StyleProviding
    let initialCenter: CLLocationCoordinate2D?
    let initialZoom: Double?
    let onZoomChanged: ((Double) -> Void)?

    // MARK: - Initialization

    /// Creates a grid selection map view with injected dependencies.
    init(
        styleManager: MapStyleManager,
        selectionManager: GridSelectionManager,
        offlineManager: OfflineManager,
        styleProviderFactory: @escaping (MapStyle) -> StyleProviding,
        initialCenter: CLLocationCoordinate2D? = nil,
        initialZoom: Double? = nil,
        onZoomChanged: ((Double) -> Void)? = nil
    ) {
        self.styleManager = styleManager
        self.selectionManager = selectionManager
        self.offlineManager = offlineManager
        self.styleProviderFactory = styleProviderFactory
        self.initialCenter = initialCenter
        self.initialZoom = initialZoom
        self.onZoomChanged = onZoomChanged
    }

    // MARK: - UIViewRepresentable

    func makeCoordinator() -> Coordinator {
        Coordinator(
            selectionManager: selectionManager,
            offlineManager: offlineManager,
            style: styleManager.currentStyle,
            onZoomChanged: onZoomChanged
        )
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView()
        mapView.delegate = context.coordinator
        mapView.automaticallyAdjustsContentInset = false

        // Set initial position
        if let center = initialCenter {
            let zoom = initialZoom ?? 10
            mapView.setCenter(center, zoomLevel: zoom, animated: false)
        } else {
            // Default to Switzerland
            mapView.setCenter(
                CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
                zoomLevel: initialZoom ?? 8,
                animated: false
            )
        }

        // Configure style
        configureStyle(mapView)

        // Add grid overlay
        context.coordinator.setupGridOverlay(on: mapView)

        // Add tap gesture for cell selection
        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        mapView.addGestureRecognizer(tapGesture)

        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Update style if changed
        if context.coordinator.currentStyle != styleManager.currentStyle {
            context.coordinator.currentStyle = styleManager.currentStyle
            configureStyle(mapView)
        }

        // Update grid overlay
        context.coordinator.updateGridOverlay(on: mapView)
    }

    // MARK: - Style Configuration

    /// Configures the map's style URL using the style provider.
    private func configureStyle(_ mapView: MLNMapView) {
        if let styleURL = try? styleProviderFactory(styleManager.currentStyle).currentStyleURL() {
            mapView.styleURL = styleURL
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        let selectionManager: GridSelectionManager
        let offlineManager: OfflineManager
        let cellProvider: GridCellProvider
        let onZoomChanged: ((Double) -> Void)?

        var currentStyle: MapStyle
        private var gridOverlay: GridOverlayRenderer?
        private weak var mapView: MLNMapView?

        init(
            selectionManager: GridSelectionManager,
            offlineManager: OfflineManager,
            style: MapStyle,
            onZoomChanged: ((Double) -> Void)?
        ) {
            self.selectionManager = selectionManager
            self.offlineManager = offlineManager
            cellProvider = GridCellProvider()
            currentStyle = style
            self.onZoomChanged = onZoomChanged
            super.init()
        }

        // MARK: - Grid Overlay Setup

        func setupGridOverlay(on mapView: MLNMapView) {
            self.mapView = mapView

            let overlay = GridOverlayRenderer(frame: mapView.bounds)
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            mapView.addSubview(overlay)
            gridOverlay = overlay

            // Initial update after layout
            DispatchQueue.main.async { [weak self] in
                self?.updateGridOverlay(on: mapView)
            }
        }

        func updateGridOverlay(on mapView: MLNMapView) {
            guard let overlay = gridOverlay else { return }

            // Skip if map doesn't have valid dimensions
            guard mapView.bounds.width > 0, mapView.bounds.height > 0 else { return }

            // Calculate render data for visible cells
            let renderData = GridOverlayRenderer.calculateRenderData(
                for: mapView,
                selectionManager: selectionManager,
                cellProvider: cellProvider,
                style: currentStyle,
                offlineManager: offlineManager
            )

            overlay.cellsToRender = renderData
        }

        // MARK: - Tap Handling

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let mapView = gesture.view as? MLNMapView else { return }

            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)

            // Determine grid zoom level
            let gridZoom = cellProvider.displayGridZoom(forMapZoom: mapView.zoomLevel)

            // Get the cell at this coordinate
            let cell = cellProvider.cellAt(coordinate: coordinate, zoom: gridZoom)

            // Toggle selection
            selectionManager.toggleCell(cell)

            // Update the overlay
            updateGridOverlay(on: mapView)
        }

        // MARK: - MLNMapViewDelegate

        func mapView(_ mapView: MLNMapView, regionWillChangeAnimated _: Bool) {
            updateGridOverlay(on: mapView)
        }

        func mapViewRegionIsChanging(_ mapView: MLNMapView) {
            // Called continuously during pan/zoom gestures
            updateGridOverlay(on: mapView)
            // Dispatch async to avoid modifying SwiftUI state during view updates
            let zoom = mapView.zoomLevel
            DispatchQueue.main.async { [weak self] in
                self?.onZoomChanged?(zoom)
            }
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated _: Bool) {
            updateGridOverlay(on: mapView)
            // Dispatch async to avoid modifying SwiftUI state during view updates
            let zoom = mapView.zoomLevel
            DispatchQueue.main.async { [weak self] in
                self?.onZoomChanged?(zoom)
            }
        }

        func mapViewDidFinishLoadingMap(_ mapView: MLNMapView) {
            updateGridOverlay(on: mapView)
        }

        func mapViewDidFinishRenderingMap(_ mapView: MLNMapView, fullyRendered: Bool) {
            if fullyRendered {
                updateGridOverlay(on: mapView)
            }
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading _: MLNStyle) {
            updateGridOverlay(on: mapView)
        }
    }
}

#Preview {
    let container = DIContainer.shared
    return GridSelectionMapView(
        styleManager: container.styleManager,
        selectionManager: GridSelectionManager(offlineManager: container.offlineManager),
        offlineManager: container.offlineManager,
        styleProviderFactory: container.styleProviderFactory,
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
