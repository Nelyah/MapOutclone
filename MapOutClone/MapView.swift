import CoreLocation
import MapLibre
import os
import SwiftUI

struct MapView: UIViewRepresentable {
    /// Style manager - uses concrete type for consistency.
    var styleManager: MapStyleManager
    /// Offline manager - optional, uses concrete type when provided.
    var offlineManager: OfflineManager?
    /// Factory for resolving style URLs without exposing style internals.
    var styleProviderFactory: (MapStyle) -> StyleProviding = { style in
        MapStyleResolverStyleProvider(style: style, context: .display)
    }

    /// Whether the map is currently in download mode (selecting regions to download).
    var isInDownloadMode: Bool = false

    /// Called when the zoom level changes, providing the current center and zoom.
    var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?

    /// Called when the grayscale mode should change, with the list of cutout regions.
    var onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?

    /// Called when user taps a non-downloaded grid cell in the overlay.
    var onGridCellTapped: ((GridCell) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(
            styleManager: styleManager,
            offlineManager: offlineManager,
            isInDownloadMode: isInDownloadMode,
            onCameraChanged: onCameraChanged,
            onGrayscaleModeChanged: onGrayscaleModeChanged,
            onGridCellTapped: onGridCellTapped
        )
    }

    func makeUIView(context: Context) -> MLNMapView {
        // Get the style URL BEFORE creating the map view to prevent MapLibre
        // from defaulting to demo tiles while we configure the view.
        let initialStyleURL = getInitialStyleURL()
        let styleURLString = initialStyleURL?.absoluteString ?? "nil"
        AppLogger.map.notice("🚀 makeUIView: Creating MLNMapView with style URL: \(styleURLString)")

        let mapView = MLNMapView(frame: .zero, styleURL: initialStyleURL)
        mapView.delegate = context.coordinator
        AppLogger.map.notice("🚀 makeUIView: Delegate set to coordinator")
        mapView.automaticallyAdjustsContentInset = false

        // Set initial camera to a reasonable location
        let initialCenter = MapConfig.defaultCenter
        let initialZoom = MapConfig.initialZoom
        mapView.setCenter(initialCenter, zoomLevel: initialZoom, animated: false)

        // Defer initial camera position report to avoid modifying SwiftUI state during view update.
        // This callback modifies @State properties in the parent view, which would cause
        // "Modifying state during view update" warnings if called synchronously here.
        DispatchQueue.main.async { [weak coordinator = context.coordinator] in
            coordinator?.onCameraChanged?(initialCenter, initialZoom)
        }

        // Allow full zoom range - overzoom will scale tiles beyond their native resolution
        mapView.maximumZoomLevel = MapConfig.maxMapZoom

        // Add interactive grid overlay for non-downloaded areas
        let gridOverlay = InteractiveGridOverlayView.create(for: mapView)
        gridOverlay.isHidden = true // Initially hidden
        gridOverlay.onCellTapped = { [weak coordinator = context.coordinator] cell in
            coordinator?.handleGridCellTapped(cell)
        }
        mapView.addSubview(gridOverlay)
        context.coordinator.gridOverlay = gridOverlay

        configureMapView(mapView)

        return mapView
    }

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Update coordinator references
        context.coordinator.offlineManager = offlineManager
        context.coordinator.isInDownloadMode = isInDownloadMode
        context.coordinator.onCameraChanged = onCameraChanged
        context.coordinator.onGrayscaleModeChanged = onGrayscaleModeChanged
        context.coordinator.onGridCellTapped = onGridCellTapped

        // IMPORTANT: Read regions to establish SwiftUI dependency
        // This ensures updateUIView is called when regions change (e.g., download completes)
        let regionsSnapshot = offlineManager?.regions ?? []
        let completedRegionsCount = regionsSnapshot.filter { $0.state == .complete }.count
        context.coordinator.completedRegionsCount = completedRegionsCount

        // Check if style needs to change
        if context.coordinator.currentStyle != styleManager.currentStyle {
            context.coordinator.currentStyle = styleManager.currentStyle
            configureMapView(mapView)
        }

        // Update grayscale overlay based on current state
        context.coordinator.updateGrayscaleOverlay(for: mapView)
    }

    /// Returns the initial style URL based on the current style setting.
    /// This is called before creating the MLNMapView to prevent default demo tiles.
    private func getInitialStyleURL() -> URL? {
        try? styleProviderFactory(styleManager.currentStyle).currentStyleURL()
    }

    private func configureMapView(_ mapView: MLNMapView) {
        if let styleURL = try? styleProviderFactory(styleManager.currentStyle).currentStyleURL() {
            AppLogger.map.notice("🎨 configureMapView: Setting styleURL to \(styleURL.absoluteString)")
            mapView.styleURL = styleURL
        } else {
            AppLogger.map.error("🎨 configureMapView: Failed to resolve style URL!")
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        var currentStyle: MapStyle
        var offlineManager: OfflineManager?
        var isInDownloadMode: Bool = false
        var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?
        var onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?
        var onGridCellTapped: ((GridCell) -> Void)?
        var completedRegionsCount: Int = 0

        /// The interactive grid overlay view for showing non-downloaded areas.
        weak var gridOverlay: InteractiveGridOverlayView?

        private let styleManager: MapStyleManager
        private var lastGrayscaleState = false

        init(
            styleManager: MapStyleManager,
            offlineManager: OfflineManager?,
            isInDownloadMode: Bool,
            onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?,
            onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?,
            onGridCellTapped: ((GridCell) -> Void)?
        ) {
            self.styleManager = styleManager
            self.offlineManager = offlineManager
            self.isInDownloadMode = isInDownloadMode
            self.onCameraChanged = onCameraChanged
            self.onGrayscaleModeChanged = onGrayscaleModeChanged
            self.onGridCellTapped = onGridCellTapped
            currentStyle = styleManager.currentStyle
            super.init()
        }

        /// Handles a tap on a non-downloaded grid cell.
        func handleGridCellTapped(_ cell: GridCell) {
            DispatchQueue.main.async { [weak self] in
                self?.onGridCellTapped?(cell)
            }
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            let currentZoom = mapView.zoomLevel
            AppLogger.map.notice("🗺️ STYLE LOADED: zoom=\(currentZoom), styleName=\(style.name ?? "unnamed")")
            AppLogger.map.notice(
                "🗺️ Blocking status: \(OfflineNetworkBlocker.shared.isBlockingEnabled ? "BLOCKING" : "ALLOWING")"
            )

            // Add bundled MBTiles source and layers for zoom 0-6
            // (not included in style JSON to avoid mbtiles:// URL issues during downloads)
            MapLayerConfigurator.addBundledMBTilesLayers(to: style)

            MapLayerConfigurator.addHillshadeLayer(to: style)
            // Create provider directly to avoid @MainActor isolation issues
            let contourProvider = MapTilerContourProvider()
            AppLogger.map.notice(
                "🗻 About to add contours - zoom=\(currentZoom), minZoomRequired=\(contourProvider.minZoom)"
            )
            MapLayerConfigurator.addContourLayers(to: style, using: contourProvider)

            // Verify contour layers using LayerRegistry
            let hasContourSource = style.source(withIdentifier: "contours") != nil
            let contourLayerIDs = style.layers
                .compactMap(\.identifier)
                .filter { $0.hasPrefix(LayerID.Namespace.contour.rawValue) }
                .joined(separator: ",")
            AppLogger.map.notice(
                "🗻 POST-ADD CHECK: source=\(hasContourSource), layers=\(contourLayerIDs)"
            )

            // Log current zoom vs required zoom prominently
            if currentZoom < Double(contourProvider.minZoom) {
                AppLogger.map.warning(
                    "⚠️ ZOOM TOO LOW for contours: current=\(currentZoom), required>=\(contourProvider.minZoom)"
                )
            }

            updateGrayscaleOverlay(for: mapView)
        }

        func mapViewDidFailLoadingMap(_: MLNMapView, withError error: any Error) {
            AppLogger.map.error("Map failed to load: \(error.localizedDescription)")
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated _: Bool) {
            updateGrayscaleOverlay(for: mapView)

            // Dispatch async to avoid modifying SwiftUI state during potential view updates.
            // While delegate methods are typically called asynchronously by MapLibre,
            // some can fire synchronously during initial map configuration.
            let center = mapView.centerCoordinate
            let zoom = mapView.zoomLevel

            // Log zoom level changes for contour debugging (minZoom=9)
            let contourMinZoom = 9.0
            let zoomString = String(format: "%.1f", zoom)
            if zoom >= contourMinZoom {
                AppLogger.map.debug("🔍 Zoom=\(zoomString) - contours SHOULD be visible")
            } else {
                AppLogger.map.debug("🔍 Zoom=\(zoomString) - contours hidden (need >=\(contourMinZoom))")
            }

            DispatchQueue.main.async { [weak self] in
                self?.onCameraChanged?(center, zoom)
            }
        }

        func mapViewRegionIsChanging(_ mapView: MLNMapView) {
            // Called continuously during pan/zoom gestures for real-time overlay updates
            updateGrayscaleOverlay(for: mapView)
        }

        // MARK: - Grid Overlay

        /// Updates the grid overlay based on current zoom level and download mode.
        func updateGrayscaleOverlay(for mapView: MLNMapView) {
            let currentZoom = mapView.zoomLevel
            let regions = offlineManager?.regions ?? []

            // Determine if grayscale should be shown
            let shouldShowGrayscale = GrayscaleOverlayService.shouldShowGrayscale(
                currentZoom: currentZoom,
                isInDownloadMode: isInDownloadMode,
                grayscaleThreshold: MapConfig.grayscaleThreshold
            )

            // Calculate cutout regions and grid cells if showing overlay
            let visibleBounds = CoordinateBounds(mapView.visibleCoordinateBounds)

            if shouldShowGrayscale {
                let cutoutBounds = GridOverlayCalculator.calculateCutoutRegions(
                    visibleBounds: visibleBounds,
                    currentZoom: currentZoom,
                    downloadedRegions: regions
                )

                let gridCells = GridOverlayCalculator.calculateVisibleGridCells(
                    mapView: mapView,
                    currentZoom: currentZoom,
                    downloadedRegions: regions
                )

                // Update the overlay
                gridOverlay?.isHidden = false
                gridOverlay?.cutoutBounds = cutoutBounds
                gridOverlay?.gridCells = gridCells
            } else {
                gridOverlay?.isHidden = true
                gridOverlay?.cutoutBounds = []
                gridOverlay?.gridCells = []
            }

            // Notify if state changed
            if shouldShowGrayscale != lastGrayscaleState {
                lastGrayscaleState = shouldShowGrayscale
                let cutoutBounds = shouldShowGrayscale
                    ? GridOverlayCalculator.calculateCutoutRegions(
                        visibleBounds: visibleBounds,
                        currentZoom: currentZoom,
                        downloadedRegions: regions
                    )
                    : []
                DispatchQueue.main.async { [weak self] in
                    self?.onGrayscaleModeChanged?(shouldShowGrayscale, cutoutBounds)
                }
            }
        }
    }
}

#Preview {
    MapView(styleManager: MapStyleManager())
        .edgesIgnoringSafeArea(.all)
}
