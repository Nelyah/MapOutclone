import CoreLocation
import MapLibre
import os
import SwiftUI

struct MapView: UIViewRepresentable {
    /// Maximum zoom level allowed for map viewing.
    /// With overzoom enabled, tiles will scale up beyond their native resolution.
    static let maxOnlineZoomLevel: Double = MapConstants.maxOnlineZoomLevel

    /// Maximum zoom level for downloaded offline regions.
    static let maxOfflineZoomLevel: Double = MapConstants.maxOfflineZoomLevel

    /// Zoom level threshold at which the grayscale overlay activates.
    /// When zoom exceeds this level without offline data, non-downloaded areas appear desaturated.
    static let grayscaleThresholdZoom: Double = MapConstants.grayscaleThresholdZoom

    @Bindable var styleManager: MapStyleManager
    var offlineManager: OfflineManaging?

    /// Whether the map is currently in download mode (selecting regions to download).
    var isInDownloadMode: Bool = false

    /// Called when the user attempts to zoom beyond the grayscale threshold without offline data.
    var onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?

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
            onZoomLimitReached: onZoomLimitReached,
            onCameraChanged: onCameraChanged,
            onGrayscaleModeChanged: onGrayscaleModeChanged,
            onGridCellTapped: onGridCellTapped
        )
    }

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView()
        mapView.delegate = context.coordinator
        mapView.automaticallyAdjustsContentInset = false

        // Set initial camera to a reasonable location
        let initialCenter = MapDefaults.defaultCenter
        let initialZoom = MapDefaults.initialZoom
        mapView.setCenter(initialCenter, zoomLevel: initialZoom, animated: false)

        // Defer initial camera position report to avoid modifying SwiftUI state during view update.
        // This callback modifies @State properties in the parent view, which would cause
        // "Modifying state during view update" warnings if called synchronously here.
        DispatchQueue.main.async { [weak coordinator = context.coordinator] in
            coordinator?.onCameraChanged?(initialCenter, initialZoom)
        }

        // Allow full zoom range - overzoom will scale tiles beyond their native resolution
        mapView.maximumZoomLevel = Self.maxOnlineZoomLevel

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
        context.coordinator.onZoomLimitReached = onZoomLimitReached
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

    private func configureMapView(_ mapView: MLNMapView) {
        let style = styleManager.currentStyle

        if let styleURL = style.styleURL {
            // Vector style - use style JSON URL directly
            mapView.styleURL = styleURL
        } else if let tileURLTemplate = style.tileURL {
            // Raster tiles - create style JSON with raster source
            if let styleURL = RasterStyleBuilder.createStyleURL(
                tileURLTemplate: tileURLTemplate,
                styleName: "OpenTopoMap",
                filename: "raster_style.json"
            ) {
                mapView.styleURL = styleURL
            }
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate {
        var currentStyle: MapStyle
        var offlineManager: OfflineManaging?
        var isInDownloadMode: Bool = false
        var onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?
        var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?
        var onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?
        var onGridCellTapped: ((GridCell) -> Void)?
        var completedRegionsCount: Int = 0

        /// The interactive grid overlay view for showing non-downloaded areas.
        weak var gridOverlay: InteractiveGridOverlayView?

        private let styleManager: MapStyleManager
        private var hasNotifiedZoomLimit = false
        private var lastGrayscaleState = false

        init(
            styleManager: MapStyleManager,
            offlineManager: OfflineManaging?,
            isInDownloadMode: Bool,
            onZoomLimitReached: ((CLLocationCoordinate2D) -> Void)?,
            onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?,
            onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?,
            onGridCellTapped: ((GridCell) -> Void)?
        ) {
            self.styleManager = styleManager
            self.offlineManager = offlineManager
            self.isInDownloadMode = isInDownloadMode
            self.onZoomLimitReached = onZoomLimitReached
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
            addHillshadeLayer(to: style)
            addContourLayers(to: style)
            updateGrayscaleOverlay(for: mapView)
        }

        func mapViewDidFailLoadingMap(_: MLNMapView, withError error: any Error) {
            AppLogger.map.error("Map failed to load: \(error.localizedDescription)")
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated _: Bool) {
            updateGrayscaleOverlay(for: mapView)
            checkGrayscaleThresholdReached(mapView)

            // Dispatch async to avoid modifying SwiftUI state during potential view updates.
            // While delegate methods are typically called asynchronously by MapLibre,
            // some can fire synchronously during initial map configuration.
            let center = mapView.centerCoordinate
            let zoom = mapView.zoomLevel
            DispatchQueue.main.async { [weak self] in
                self?.onCameraChanged?(center, zoom)
            }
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
                grayscaleThreshold: MapView.grayscaleThresholdZoom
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

        /// Checks if the grayscale threshold is reached and notifies if needed.
        private func checkGrayscaleThresholdReached(_ mapView: MLNMapView) {
            let center = mapView.centerCoordinate
            let currentZoom = mapView.zoomLevel

            // If at grayscale threshold and no offline data, notify (for download prompt)
            if currentZoom >= MapView.grayscaleThresholdZoom - 0.5 {
                let hasOfflineData = offlineManager?.isRegionDownloaded(
                    at: center,
                    zoom: Int(currentZoom),
                    style: currentStyle
                ) ?? false

                if !hasOfflineData, !hasNotifiedZoomLimit {
                    hasNotifiedZoomLimit = true
                    // Dispatch async to avoid modifying SwiftUI state during view updates
                    DispatchQueue.main.async { [weak self] in
                        self?.onZoomLimitReached?(center)
                    }
                }
            } else {
                // Reset when zoomed out
                hasNotifiedZoomLimit = false
            }
        }

        // MARK: - Hillshade

        private func addHillshadeLayer(to style: MLNStyle) {
            // Skip if hillshade already exists (e.g., from style reload)
            guard style.source(withIdentifier: "terrain-dem") == nil else { return }

            // Create DEM source using AWS Terrain Tiles (Terrarium encoding)
            let demSource = MLNRasterDEMSource(
                identifier: "terrain-dem",
                tileURLTemplates: ["https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"],
                options: [
                    .tileSize: 256,
                    .maximumZoomLevel: 14,
                    .demEncoding: NSNumber(value: MLNDEMEncoding.terrarium.rawValue),
                ]
            )
            style.addSource(demSource)

            // Create hillshade layer
            let hillshade = MLNHillshadeStyleLayer(identifier: "hillshade", source: demSource)
            hillshade.hillshadeExaggeration = NSExpression(forConstantValue: 0.3)
            hillshade.hillshadeIlluminationDirection = NSExpression(forConstantValue: 315)
            hillshade.hillshadeShadowColor = NSExpression(forConstantValue: UIColor.black.withAlphaComponent(0.3))
            hillshade.hillshadeHighlightColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.3))

            // Insert below first symbol layer so labels stay on top
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(hillshade, below: firstSymbol)
            } else {
                style.addLayer(hillshade)
            }
        }

        // MARK: - Contour Lines

        /// Adds contour lines from Thunderforest vector tiles.
        private func addContourLayers(to style: MLNStyle) {
            // Skip if already added
            guard style.source(withIdentifier: "contours") == nil else { return }

            // Create vector tile source for Thunderforest outdoors-v2
            let apiKey = Secrets.thunderforestAPIKey
            let baseURL = "https://a.tile.thunderforest.com/thunderforest.outdoors-v2"
            let tileURL = "\(baseURL)/{z}/{x}/{y}.vector.pbf?apikey=\(apiKey)"

            let contourSource = MLNVectorTileSource(
                identifier: "contours",
                tileURLTemplates: [tileURL],
                options: [
                    .minimumZoomLevel: 9,
                    .maximumZoomLevel: 14,
                ]
            )
            style.addSource(contourSource)

            // Simple contour line layer
            let contourLines = MLNLineStyleLayer(identifier: "contour-lines", source: contourSource)
            contourLines.sourceLayerIdentifier = "elevation"
            contourLines.lineColor = NSExpression(forConstantValue: UIColor.brown.withAlphaComponent(0.6))
            contourLines.lineWidth = NSExpression(forConstantValue: 0.5)

            // Insert below labels
            if let firstSymbol = style.layers.first(where: { $0 is MLNSymbolStyleLayer }) {
                style.insertLayer(contourLines, below: firstSymbol)
            } else {
                style.addLayer(contourLines)
            }
        }
    }
}

#Preview {
    MapView(styleManager: MapStyleManager())
        .edgesIgnoringSafeArea(.all)
}
