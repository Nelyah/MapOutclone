import CoreLocation
import MapLibre
import os
import SwiftUI

struct MapView: UIViewRepresentable {
    /// Style manager - uses concrete type for consistency.
    var styleManager: MapStyleManager
    /// Offline manager - optional, uses concrete type when provided.
    var offlineManager: OfflineManager?
    /// Trail repository for loading cached trail data.
    var trailRepository: TrailRepository = FileTrailRepository()

    /// Whether the map is currently in download mode (selecting regions to download).
    var isInDownloadMode: Bool = false

    /// Called when the zoom level changes, providing the current center and zoom.
    var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?

    /// Called when the grayscale mode should change, with the list of cutout regions.
    var onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?

    /// Called when user taps a non-downloaded grid cell in the overlay.
    var onGridCellTapped: ((GridCell) -> Void)?

    /// Called when user taps on a trail, providing the trail data for display.
    var onTrailTapped: ((CachedTrail) -> Void)?

    /// Creates a coordinator that bridges UIKit delegate callbacks to SwiftUI state.
    func makeCoordinator() -> Coordinator {
        Coordinator(
            styleManager: styleManager,
            offlineManager: offlineManager,
            trailRepository: trailRepository,
            isInDownloadMode: isInDownloadMode,
            onCameraChanged: onCameraChanged,
            onGrayscaleModeChanged: onGrayscaleModeChanged,
            onGridCellTapped: onGridCellTapped,
            onTrailTapped: onTrailTapped
        )
    }

    /// Creates and configures the backing `MLNMapView`.
    ///
    /// - Parameter context: SwiftUI context containing the coordinator.
    /// - Returns: Configured map view instance.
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

        // NOTE: Style URL is already set in MLNMapView constructor above.
        // Do NOT call configureMapView() here as it would set styleURL again,
        // causing MapLibre to cancel the first load and restart.

        // Add tap gesture recognizer for trail detection
        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tapGesture.delegate = context.coordinator
        mapView.addGestureRecognizer(tapGesture)
        context.coordinator.mapView = mapView

        return mapView
    }

    /// Updates map view bindings and reloads style when style configuration changes.
    ///
    /// - Parameters:
    ///   - mapView: The existing map view instance.
    ///   - context: SwiftUI context containing the coordinator.
    func updateUIView(_ mapView: MLNMapView, context: Context) {
        // Update coordinator references
        context.coordinator.offlineManager = offlineManager
        context.coordinator.isInDownloadMode = isInDownloadMode
        context.coordinator.onCameraChanged = onCameraChanged
        context.coordinator.onGrayscaleModeChanged = onGrayscaleModeChanged
        context.coordinator.onGridCellTapped = onGridCellTapped
        context.coordinator.onTrailTapped = onTrailTapped

        // IMPORTANT: Read regions to establish SwiftUI dependency
        // This ensures updateUIView is called when regions change (e.g., download completes)
        let regionsSnapshot = offlineManager?.regions ?? []
        let completedRegionsCount = regionsSnapshot.filter { $0.state == .complete }.count
        context.coordinator.completedRegionsCount = completedRegionsCount

        // DEBUG: Log region states on each update
        let regionStates = regionsSnapshot.map { "\($0.id.uuidString.prefix(8)):\($0.state)" }
        AppLogger.offline.notice("🔍 updateUIView: regions=\(regionStates.joined(separator: ", ")), complete=\(completedRegionsCount)")

        // Check if style or layer configuration needs to change
        if context.coordinator.shouldReloadStyle(for: styleManager) {
            context.coordinator.currentStyle = styleManager.currentStyle
            context.coordinator.currentLayerConfiguration = styleManager.layerConfiguration
            configureMapView(mapView)
        }

        // Update grayscale overlay based on current state
        context.coordinator.updateGrayscaleOverlay(for: mapView)
    }

    /// Returns the initial style URL based on the current style setting.
    /// This is called before creating the MLNMapView to prevent default demo tiles.
    private func getInitialStyleURL() -> URL? {
        styleManager.currentRenderStyleURL
    }

    /// Applies the resolved render style URL to the map view.
    ///
    /// - Parameter mapView: The map view to configure.
    private func configureMapView(_ mapView: MLNMapView) {
        if let styleURL = styleManager.currentRenderStyleURL {
            AppLogger.map.notice("🎨 configureMapView: Setting styleURL to \(styleURL.absoluteString)")
            mapView.styleURL = styleURL
        } else {
            AppLogger.map.error("🎨 configureMapView: Failed to resolve style URL!")
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, MLNMapViewDelegate, UIGestureRecognizerDelegate {
        var currentStyle: MapStyle
        var currentLayerConfiguration: MapLayerConfiguration
        var offlineManager: OfflineManager?
        var isInDownloadMode: Bool = false
        var onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?
        var onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?
        var onGridCellTapped: ((GridCell) -> Void)?
        var onTrailTapped: ((CachedTrail) -> Void)?
        var completedRegionsCount: Int = 0

        /// The interactive grid overlay view for showing non-downloaded areas.
        weak var gridOverlay: InteractiveGridOverlayView?

        /// Reference to the map view for coordinate conversion.
        weak var mapView: MLNMapView?

        private let styleManager: MapStyleManager
        private let trailRepository: TrailRepository
        private var lastGrayscaleState = false
        private var lastReportedCutoutBounds: [CoordinateBounds] = []

        init(
            styleManager: MapStyleManager,
            offlineManager: OfflineManager?,
            trailRepository: TrailRepository,
            isInDownloadMode: Bool,
            onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?,
            onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?,
            onGridCellTapped: ((GridCell) -> Void)?,
            onTrailTapped: ((CachedTrail) -> Void)?
        ) {
            self.styleManager = styleManager
            self.offlineManager = offlineManager
            self.trailRepository = trailRepository
            self.isInDownloadMode = isInDownloadMode
            self.onCameraChanged = onCameraChanged
            self.onGrayscaleModeChanged = onGrayscaleModeChanged
            self.onGridCellTapped = onGridCellTapped
            self.onTrailTapped = onTrailTapped
            currentStyle = styleManager.currentStyle
            currentLayerConfiguration = styleManager.layerConfiguration
            super.init()
        }

        /// Determines if style needs reloading based on style or configuration changes.
        func shouldReloadStyle(for styleManager: MapStyleManager) -> Bool {
            currentStyle != styleManager.currentStyle ||
                currentLayerConfiguration != styleManager.layerConfiguration
        }

        /// Returns the layer configuration to apply after a style finishes loading.
        ///
        /// Uses coordinator state so post-load overlays follow the user's active
        /// layer toggles rather than resetting to defaults.
        func postLoadLayerConfiguration() -> MapLayerConfiguration {
            currentLayerConfiguration
        }

        /// Handles a tap on a non-downloaded grid cell.
        func handleGridCellTapped(_ cell: GridCell) {
            DispatchQueue.main.async { [weak self] in
                self?.onGridCellTapped?(cell)
            }
        }

        // MARK: - Trail Tap Detection

        /// Handles tap gesture to detect trail selection.
        ///
        /// Converts the tap point to a map coordinate and searches for nearby trails
        /// in the region containing that coordinate.
        ///
        /// - Parameter gesture: The tap gesture recognizer.
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended else { return }
            guard let mapView else { return }

            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            let config = currentLayerConfiguration

            Task {
                if let trail = await findTrailAtCoordinateAsync(coordinate, configuration: config) {
                    await MainActor.run {
                        onTrailTapped?(trail)
                    }
                }
            }
        }

        /// Finds the first completed region with trail data containing the coordinate.
        /// Must be called on MainActor since offlineManager is @MainActor-isolated.
        @MainActor
        private func findRegionWithTrails(at coordinate: CLLocationCoordinate2D) -> UUID? {
            guard let regions = offlineManager?.regions else { return nil }

            return regions
                .filter { $0.state == .complete && $0.hasTrailData }
                .filter { $0.bounds.contains(coordinate) }
                .first?.id
        }

        /// Finds the closest trail to the tapped coordinate asynchronously.
        ///
        /// Loads trails from the region containing the coordinate, filters by
        /// configuration and proximity, then returns the closest match.
        ///
        /// - Parameters:
        ///   - coordinate: The tapped map coordinate.
        ///   - configuration: The current map layer configuration for filtering.
        /// - Returns: The closest matching trail within tap threshold, or nil if none found.
        private func findTrailAtCoordinateAsync(
            _ coordinate: CLLocationCoordinate2D,
            configuration: MapLayerConfiguration
        ) async -> CachedTrail? {
            guard let regionId = await findRegionWithTrails(at: coordinate) else { return nil }

            // Load trails off main thread
            let trails: [CachedTrail]? = await Task.detached { [trailRepository] in
                try? trailRepository.loadTrails(for: regionId)
            }.value

            guard let trails else { return nil }

            return trails
                .filter { $0.matches(configuration) }
                .filter { $0.isNear(coordinate) }
                .min { $0.distanceFromPoint(coordinate) < $1.distanceFromPoint(coordinate) }
        }

        // MARK: - UIGestureRecognizerDelegate

        /// Allows simultaneous gesture recognition with map gestures.
        ///
        /// This ensures that tap gestures for trail detection don't interfere
        /// with MapLibre's built-in pan, pinch, and zoom gestures.
        func gestureRecognizer(
            _: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            let currentZoom = mapView.zoomLevel
            AppLogger.map.notice("🗺️ STYLE LOADED: zoom=\(currentZoom), styleName=\(style.name ?? "unnamed")")

            // Log active download state on MainActor since offlineManager is @MainActor-isolated
            Task { @MainActor in
                let hasActiveDownloads = (offlineManager?.activeDownloadCount ?? 0) > 0
                AppLogger.map.notice("🗺️ Active download state: \(hasActiveDownloads ? "ACTIVE" : "IDLE")")
            }

            // Apply programmatic overlays (hillshade requires MLNRasterDEMSource)
            // Note: applyPostLoadModifications already applies MBTiles source internally,
            // so we do NOT call addBundledMBTilesLayers separately to avoid duplicate application.
            let configuration = postLoadLayerConfiguration()
            MapLayerConfigurator.applyPostLoadModifications(
                to: style,
                configuration: configuration,
                contourProvider: ThunderforestContourProvider()
            )

            MapLayerConfigurator.verifyContourLayers(in: style)

            // Update grayscale overlay based on downloaded regions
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
        ///
        /// Accesses offlineManager.regions via MainActor.assumeIsolated since
        /// MapLibre delegate callbacks always execute on the main thread.
        func updateGrayscaleOverlay(for mapView: MLNMapView) {
            let currentZoom = mapView.zoomLevel
            let regions: [OfflineRegion] = MainActor.assumeIsolated {
                offlineManager?.regions ?? []
            }

            // Determine if grayscale should be shown
            let shouldShowGrayscale = GrayscaleOverlayService.shouldShowGrayscale(
                currentZoom: currentZoom,
                isInDownloadMode: isInDownloadMode,
                grayscaleThreshold: MapConfig.grayscaleThreshold
            )

            // Calculate cutout regions and grid cells if showing overlay
            let visibleBounds = CoordinateBounds(mapView.visibleCoordinateBounds)
            let cutoutBounds = shouldShowGrayscale
                ? GridOverlayCalculator.calculateCutoutRegions(
                    visibleBounds: visibleBounds,
                    currentZoom: currentZoom,
                    downloadedRegions: regions,
                    style: currentStyle
                )
                : []

            if shouldShowGrayscale {
                let gridCells = GridOverlayCalculator.calculateVisibleGridCells(
                    mapView: mapView,
                    currentZoom: currentZoom,
                    downloadedRegions: regions,
                    style: currentStyle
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

            // Notify when grayscale visibility toggles OR when cutout geometry changes.
            let didGrayscaleStateChange = shouldShowGrayscale != lastGrayscaleState
            let didCutoutsChange = cutoutBounds != lastReportedCutoutBounds
            if didGrayscaleStateChange || didCutoutsChange {
                lastGrayscaleState = shouldShowGrayscale
                lastReportedCutoutBounds = cutoutBounds
                DispatchQueue.main.async { [weak self] in
                    self?.onGrayscaleModeChanged?(shouldShowGrayscale, cutoutBounds)
                }
            }
        }
    }
}

#Preview {
    let container = DIContainer.shared
    return MapView(
        styleManager: container.styleManager,
        offlineManager: container.offlineManager,
        trailRepository: container.trailRepository
    )
    .edgesIgnoringSafeArea(.all)
}
