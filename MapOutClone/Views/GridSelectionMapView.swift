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
    let interactivityPolicy: any InteractivityPolicyProviding
    let isInSelectionMode: Bool
    let initialCenter: CLLocationCoordinate2D?
    let initialZoom: Double?
    let onZoomChanged: ((Double) -> Void)?

    // MARK: - Initialization

    /// Creates a grid selection map view with injected dependencies.
    init(
        styleManager: MapStyleManager,
        selectionManager: GridSelectionManager,
        offlineManager: OfflineManager,
        interactivityPolicy: any InteractivityPolicyProviding = InteractivityPolicyEngine(),
        isInSelectionMode: Bool = true,
        initialCenter: CLLocationCoordinate2D? = nil,
        initialZoom: Double? = nil,
        onZoomChanged: ((Double) -> Void)? = nil
    ) {
        self.styleManager = styleManager
        self.selectionManager = selectionManager
        self.offlineManager = offlineManager
        self.interactivityPolicy = interactivityPolicy
        self.isInSelectionMode = isInSelectionMode
        self.initialCenter = initialCenter
        self.initialZoom = initialZoom
        self.onZoomChanged = onZoomChanged
    }

    // MARK: - UIViewRepresentable

    func makeCoordinator() -> Coordinator {
        Coordinator(
            selectionManager: selectionManager,
            offlineManager: offlineManager,
            interactivityPolicy: interactivityPolicy,
            isInSelectionMode: isInSelectionMode,
            style: styleManager.currentStyle,
            layerConfiguration: styleManager.layerConfiguration,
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
        // IMPORTANT: Read regions to establish SwiftUI dependency.
        // This ensures updateUIView is called when region completion state changes.
        let regionsSnapshot = offlineManager.regions
        let completedRegionsCount = regionsSnapshot.filter { $0.state == .complete }.count
        context.coordinator.refreshMapIfCompletedRegionsIncreased(
            on: mapView,
            newCompletedRegionsCount: completedRegionsCount
        )

        // Update style if changed
        if context.coordinator.shouldReloadStyle(for: styleManager) {
            context.coordinator.currentStyle = styleManager.currentStyle
            context.coordinator.currentLayerConfiguration = styleManager.layerConfiguration
            configureStyle(mapView)
        }

        // Update grid overlay
        context.coordinator.updateGridOverlay(on: mapView)
    }

    // MARK: - Style Configuration

    /// Configures the map's style URL using the style manager.
    private func configureStyle(_ mapView: MLNMapView) {
        if let styleURL = styleManager.currentRenderStyleURL {
            mapView.styleURL = styleURL
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        let selectionManager: GridSelectionManager
        let offlineManager: OfflineManager
        let interactivityPolicy: any InteractivityPolicyProviding
        let isInSelectionMode: Bool
        let cellProvider: GridCellProvider
        let onZoomChanged: ((Double) -> Void)?
        let downloadSelectionZoom: Int

        var currentStyle: MapStyle
        var currentLayerConfiguration: MapLayerConfiguration
        private var completedRegionRefreshTracker = CompletedRegionRefreshTracker()
        private var gridOverlay: GridOverlayRenderer?
        private weak var mapView: MLNMapView?

        /// Exposes tracker state for compatibility with existing coordinator tests.
        var completedRegionsCount: Int {
            get { completedRegionRefreshTracker.completedRegionsCount }
            set { completedRegionRefreshTracker.completedRegionsCount = newValue }
        }

        init(
            selectionManager: GridSelectionManager,
            offlineManager: OfflineManager,
            interactivityPolicy: any InteractivityPolicyProviding,
            isInSelectionMode: Bool,
            style: MapStyle,
            layerConfiguration: MapLayerConfiguration,
            onZoomChanged: ((Double) -> Void)?
        ) {
            self.selectionManager = selectionManager
            self.offlineManager = offlineManager
            self.interactivityPolicy = interactivityPolicy
            self.isInSelectionMode = isInSelectionMode
            cellProvider = GridCellProvider()
            currentStyle = style
            currentLayerConfiguration = layerConfiguration
            self.onZoomChanged = onZoomChanged
            downloadSelectionZoom = Int(MapConfig.grayscaleThreshold)
            super.init()
        }

        /// Determines whether style should be reloaded.
        ///
        /// - Parameter styleManager: Active style manager.
        /// - Returns: `true` when style or layer configuration changed.
        func shouldReloadStyle(for styleManager: MapStyleManager) -> Bool {
            MapCoordinatorSupport.shouldReloadStyle(
                currentStyle: currentStyle,
                currentLayerConfiguration: currentLayerConfiguration,
                styleManager: styleManager
            )
        }

        /// Reloads style when newly completed regions become available.
        ///
        /// - Parameters:
        ///   - mapView: Map view to refresh.
        ///   - newCompletedRegionsCount: New completed region count snapshot.
        func refreshMapIfCompletedRegionsIncreased(
            on mapView: MLNMapView,
            newCompletedRegionsCount: Int
        ) {
            _ = MapCoordinatorSupport.reloadStyleIfCompletedRegionsIncreased(
                tracker: &completedRegionRefreshTracker,
                on: mapView,
                newCompletedRegionsCount: newCompletedRegionsCount
            )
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
                offlineManager: offlineManager,
                fixedGridZoom: downloadSelectionZoom,
                showPreviewLevels: false
            )

            overlay.cellsToRender = renderData
        }

        // MARK: - Tap Handling

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let mapView = gesture.view as? MLNMapView else { return }

            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)

            // Get the cell at this coordinate
            let cell = cellProvider.cellAt(coordinate: coordinate, zoom: downloadSelectionZoom)

            guard shouldHandleSelectionGridTap(cell, mapZoom: mapView.zoomLevel) else {
                return
            }

            // Toggle selection at canonical download granularity
            selectionManager.toggleDownloadCell(cell)

            // Update the overlay
            updateGridOverlay(on: mapView)
        }

        /// Returns whether a selection-grid tap should be processed.
        ///
        /// - Parameters:
        ///   - cell: Tapped selection cell.
        ///   - mapZoom: Current map zoom.
        /// - Returns: `true` when domain and render-gate checks pass.
        func shouldHandleSelectionGridTap(_ cell: GridCell, mapZoom: Double) -> Bool {
            let state = InteractivityState(
                zoom: mapZoom,
                isInDownloadMode: true,
                isInSelectionMode: isInSelectionMode,
                layerConfiguration: currentLayerConfiguration,
                visibleBounds: mapView.map { CoordinateBounds($0.visibleCoordinateBounds) },
                downloadedRegions: offlineManager.regions,
                currentStyle: currentStyle
            )
            let decision = interactivityPolicy.decision(for: .selectionGrid, state: state)
            guard decision.isInteractable else { return false }

            switch decision.renderGate {
            case .visibleGridCells:
                guard let mapView else { return false }
                return visiblePrimarySelectionCells(on: mapView).contains { $0.cell == cell }
            case .none, .visibleFeatures:
                return true
            }
        }

        /// Calculates currently visible primary selection cells at tap-time.
        ///
        /// Deriving candidates from current map state prevents stale tap-gating
        /// decisions when the camera moves between overlay updates.
        ///
        /// - Parameter mapView: Map view used for coordinate conversion.
        /// - Returns: Primary (depth 0) cells currently visible and tappable.
        func visiblePrimarySelectionCells(on mapView: MLNMapView) -> [GridOverlayRenderer.CellRenderData] {
            GridOverlayRenderer.calculateRenderData(
                for: mapView,
                selectionManager: selectionManager,
                cellProvider: cellProvider,
                style: currentStyle,
                offlineManager: offlineManager,
                fixedGridZoom: downloadSelectionZoom,
                showPreviewLevels: false
            )
            .filter { $0.depth == 0 }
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
            guard let style = mapView.style else {
                updateGridOverlay(on: mapView)
                return
            }

            // Apply post-load runtime overlays (hillshade and mbtiles source).
            MapCoordinatorSupport.applyPostLoadStyleConfiguration(
                to: style,
                configuration: currentLayerConfiguration
            )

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
        initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
    )
}
