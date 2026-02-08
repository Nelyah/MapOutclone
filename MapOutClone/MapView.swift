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

    /// Provider for trail layer filters and rendered identity extraction.
    var trailTileProvider: TrailTileProviding = OpenFreeMapTrailProvider()

    /// Shared policy engine for target interactivity rules.
    var interactivityPolicy: any InteractivityPolicyProviding = InteractivityPolicyEngine()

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
            trailTileProvider: trailTileProvider,
            interactivityPolicy: interactivityPolicy,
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
        context.coordinator.refreshMapIfCompletedRegionsIncreased(
            on: mapView,
            newCompletedRegionsCount: completedRegionsCount
        )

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
        private var completedRegionRefreshTracker = CompletedRegionRefreshTracker()

        /// The interactive grid overlay view for showing non-downloaded areas.
        weak var gridOverlay: InteractiveGridOverlayView?

        /// Reference to the map view for coordinate conversion.
        weak var mapView: MLNMapView?

        /// Exposes tracker state for compatibility with existing coordinator tests.
        var completedRegionsCount: Int {
            get { completedRegionRefreshTracker.completedRegionsCount }
            set { completedRegionRefreshTracker.completedRegionsCount = newValue }
        }

        private let styleManager: MapStyleManager
        private let trailRepository: TrailRepository
        private let trailTileProvider: TrailTileProviding
        private let interactivityPolicy: any InteractivityPolicyProviding
        private let trailIdentityMatcher = TrailFeatureIdentityMatcher()
        private let trailTapHitAreaHalfSize: CGFloat = 20
        private var lastGrayscaleState = false
        private var lastReportedCutoutBounds: [CoordinateBounds] = []

        /// Optional test hook for deterministic rendered-feature DTO injection.
        var renderedFeatureAttributesProvider: ((MLNMapView, CGPoint, [LayerID]) -> [RenderedFeatureAttributes])?

        /// Optional test hook for deterministic visible-grid candidate injection.
        var visibleGridCellsProvider: ((MLNMapView, Double, [OfflineRegion], MapStyle) -> [InteractiveGridOverlayView.GridCellRenderData])?

        init(
            styleManager: MapStyleManager,
            offlineManager: OfflineManager?,
            trailRepository: TrailRepository,
            trailTileProvider: TrailTileProviding,
            interactivityPolicy: any InteractivityPolicyProviding,
            isInDownloadMode: Bool,
            onCameraChanged: ((CLLocationCoordinate2D, Double) -> Void)?,
            onGrayscaleModeChanged: ((_ shouldShow: Bool, _ cutoutBounds: [CoordinateBounds]) -> Void)?,
            onGridCellTapped: ((GridCell) -> Void)?,
            onTrailTapped: ((CachedTrail) -> Void)?
        ) {
            self.styleManager = styleManager
            self.offlineManager = offlineManager
            self.trailRepository = trailRepository
            self.trailTileProvider = trailTileProvider
            self.interactivityPolicy = interactivityPolicy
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
            MapCoordinatorSupport.shouldReloadStyle(
                currentStyle: currentStyle,
                currentLayerConfiguration: currentLayerConfiguration,
                styleManager: styleManager
            )
        }

        /// Reloads map style when newly completed downloads become available.
        ///
        /// Offline packs update cache contents, but visible tiles are not always
        /// re-requested immediately at a static camera. Reloading style when the
        /// number of complete regions increases forces visible tile refresh.
        ///
        /// - Parameters:
        ///   - mapView: Map view to refresh.
        ///   - newCompletedRegionsCount: Newly observed count of completed regions.
        func refreshMapIfCompletedRegionsIncreased(
            on mapView: MLNMapView,
            newCompletedRegionsCount: Int
        ) {
            let previousCompletedRegionsCount = completedRegionRefreshTracker.completedRegionsCount
            let didReload = MapCoordinatorSupport.reloadStyleIfCompletedRegionsIncreased(
                tracker: &completedRegionRefreshTracker,
                on: mapView,
                newCompletedRegionsCount: newCompletedRegionsCount
            )
            guard didReload else {
                return
            }

            AppLogger.offline.notice(
                "🔄 Completed regions increased (\(previousCompletedRegionsCount) -> \(newCompletedRegionsCount)); reloading map style"
            )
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
            guard let mapView else { return }
            guard shouldHandleMapGridTap(cell, on: mapView) else { return }

            DispatchQueue.main.async { [weak self] in
                self?.onGridCellTapped?(cell)
            }
        }

        /// Returns whether the tapped map-grid cell is eligible and render-gated.
        ///
        /// - Parameters:
        ///   - cell: Grid cell tapped by the user.
        ///   - mapView: Map view context at tap-time.
        /// - Returns: `true` when tap should be forwarded to UI callbacks.
        func shouldHandleMapGridTap(_ cell: GridCell, on mapView: MLNMapView) -> Bool {
            let decision = mapGridInteractivityDecision(atZoom: mapView.zoomLevel)
            guard decision.isInteractable else { return false }

            switch decision.renderGate {
            case .visibleGridCells:
                let regions: [OfflineRegion] = MainActor.assumeIsolated { offlineManager?.regions ?? [] }
                let visibleCells: [InteractiveGridOverlayView.GridCellRenderData] = if let visibleGridCellsProvider {
                    visibleGridCellsProvider(
                        mapView,
                        mapView.zoomLevel,
                        regions,
                        currentStyle
                    )
                } else {
                    GridOverlayCalculator.calculateVisibleGridCells(
                        mapView: mapView,
                        currentZoom: mapView.zoomLevel,
                        downloadedRegions: regions,
                        style: currentStyle
                    )
                }
                return visibleCells.contains { $0.cell == cell && !$0.isDownloaded }
            case .none, .visibleFeatures:
                return true
            }
        }

        /// Evaluates map-grid interactivity policy from canonical state.
        ///
        /// - Parameter zoom: Current map zoom level.
        /// - Returns: Interactivity decision for map-grid taps.
        func mapGridInteractivityDecision(atZoom zoom: Double) -> InteractivityDecision {
            let state = InteractivityState(
                zoom: zoom,
                isInDownloadMode: isInDownloadMode,
                isInSelectionMode: false,
                layerConfiguration: currentLayerConfiguration,
                visibleBounds: nil,
                downloadedRegions: MainActor.assumeIsolated { offlineManager?.regions ?? [] },
                currentStyle: currentStyle
            )

            return interactivityPolicy.decision(for: .mapGrid, state: state)
        }

        // MARK: - Trail Tap Detection

        /// Handles tap gesture to detect trail selection.
        ///
        /// Interaction flow:
        /// 1. Evaluate domain policy.
        /// 2. Query rendered features in a tight tap rect.
        /// 3. Extract provider-defined OSM identities.
        /// 4. Resolve nearest matching cached trail constrained by rendered identities.
        ///
        /// - Parameter gesture: The tap gesture recognizer.
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended else { return }
            guard let mapView else { return }

            let point = gesture.location(in: mapView)
            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            let config = currentLayerConfiguration
            let currentZoom = mapView.zoomLevel

            // Check domain policy (no render gate required - using proximity-only matching)
            guard shouldDetectTrailTap(atZoom: currentZoom, configuration: config) else {
                return
            }

            Task {
                // Use proximity-only matching (OpenMapTiles lacks osm_id for identity validation)
                if let trail = await findTrailAtCoordinateAsync(
                    coordinate,
                    configuration: config,
                    renderedIdentities: nil
                ) {
                    await MainActor.run {
                        onTrailTapped?(trail)
                    }
                }
            }
        }

        /// Returns whether trail tap detection should run for the given zoom/configuration.
        ///
        /// - Parameters:
        ///   - zoom: Current map zoom level.
        ///   - configuration: Active layer visibility configuration.
        /// - Returns: `true` when domain policy allows trail interaction.
        func shouldDetectTrailTap(atZoom zoom: Double, configuration: MapLayerConfiguration) -> Bool {
            trailInteractivityDecision(
                atZoom: zoom,
                configuration: configuration
            ).isInteractable
        }

        /// Evaluates trail interactivity policy from canonical state.
        ///
        /// - Parameters:
        ///   - zoom: Current map zoom level.
        ///   - configuration: Active layer visibility configuration.
        /// - Returns: Interactivity decision containing eligibility and render gate.
        func trailInteractivityDecision(
            atZoom zoom: Double,
            configuration: MapLayerConfiguration
        ) -> InteractivityDecision {
            let state = InteractivityState(
                zoom: zoom,
                isInDownloadMode: isInDownloadMode,
                isInSelectionMode: false,
                layerConfiguration: configuration,
                visibleBounds: nil,
                downloadedRegions: MainActor.assumeIsolated { offlineManager?.regions ?? [] },
                currentStyle: currentStyle
            )

            return interactivityPolicy.decision(for: .trails, state: state)
        }

        /// Returns rendered trail identities at the tap location.
        ///
        /// - Parameters:
        ///   - point: Tap point in map view coordinates.
        ///   - mapView: Map view used for rendered-feature queries.
        ///   - zoom: Current map zoom level.
        ///   - configuration: Current layer toggle configuration.
        /// - Returns: Set of rendered trail identities extracted via provider contract.
        func renderedTrailIdentities(
            at point: CGPoint,
            on mapView: MLNMapView,
            zoom: Double,
            configuration: MapLayerConfiguration
        ) -> Set<TrailFeatureIdentity> {
            let decision = trailInteractivityDecision(atZoom: zoom, configuration: configuration)
            guard decision.isInteractable else { return [] }

            let layerIDs = renderGateLayerIDs(from: decision.renderGate)
            guard !layerIDs.isEmpty else { return [] }

            let attributes = renderedFeatureAttributes(at: point, on: mapView, layerIDs: layerIDs)
            guard !attributes.isEmpty else { return [] }

            let identities = attributes.flatMap { trailTileProvider.extractTrailIdentities(from: $0) }
            return Set(identities)
        }

        /// Resolves style layer identifiers from a render-gate declaration.
        ///
        /// - Parameter renderGate: Render-gate metadata from policy engine.
        /// - Returns: Layer IDs to query for rendered trail features.
        func renderGateLayerIDs(from renderGate: RenderGate) -> [LayerID] {
            switch renderGate {
            case let .visibleFeatures(layerIDs):
                layerIDs
            case .none, .visibleGridCells:
                []
            }
        }

        /// Retrieves rendered-feature attributes for a tap-constrained query region.
        ///
        /// - Parameters:
        ///   - point: Tap point in map coordinates.
        ///   - mapView: Map view to query.
        ///   - layerIDs: Layer IDs to include in query.
        /// - Returns: Rendered-feature DTOs for matching features.
        func renderedFeatureAttributes(
            at point: CGPoint,
            on mapView: MLNMapView,
            layerIDs: [LayerID]
        ) -> [RenderedFeatureAttributes] {
            if let renderedFeatureAttributesProvider {
                return renderedFeatureAttributesProvider(mapView, point, layerIDs)
            }

            let hitRect = trailTapQueryRect(around: point)
            let layerIdentifiers = Set(layerIDs.map(\.identifier))
            let features = mapView.visibleFeatures(
                in: hitRect,
                styleLayerIdentifiers: layerIdentifiers
            )

            return features.map(RenderedFeatureAttributesAdapter.adapt(feature:))
        }

        // Trail lookup helpers live in a dedicated extension below.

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
            MapCoordinatorSupport.applyPostLoadStyleConfiguration(
                to: style,
                configuration: configuration
            )

            // Verify contour label layer loaded
            if let layer = style.layer(withIdentifier: LayerID.contourLabel.identifier) {
                AppLogger.map.info("✓ Contour label layer loaded: \(layer)")
            } else {
                AppLogger.map.warning("✗ Contour label layer MISSING")
            }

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

            // Log zoom level for contour label debugging
            AppLogger.map.info("🗺️ Zoom: \(zoom, privacy: .public)")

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

extension MapView.Coordinator {
    /// Builds a tight rendered-feature query rectangle around a tap point.
    ///
    /// - Parameter point: Tap point in map coordinates.
    /// - Returns: Query rectangle centered on tap point.
    func trailTapQueryRect(around point: CGPoint) -> CGRect {
        CGRect(
            x: point.x - trailTapHitAreaHalfSize,
            y: point.y - trailTapHitAreaHalfSize,
            width: trailTapHitAreaHalfSize * 2,
            height: trailTapHitAreaHalfSize * 2
        )
    }

    /// Resolves the closest trail constrained by rendered identity candidates.
    ///
    /// - Parameters:
    ///   - trails: Candidate trails loaded from cache.
    ///   - coordinate: Tap coordinate.
    ///   - configuration: Current layer toggle configuration.
    ///   - renderedIdentities: Identities extracted from rendered features.
    /// - Returns: Closest matching trail or `nil` when no identity-constrained match exists.
    func resolveTrail(
        from trails: [CachedTrail],
        at coordinate: CLLocationCoordinate2D,
        configuration: MapLayerConfiguration,
        renderedIdentities: Set<TrailFeatureIdentity>?
    ) -> CachedTrail? {
        var candidates = trails

        // Only filter by identity if provided (won't be in production)
        if let identities = renderedIdentities, !identities.isEmpty {
            candidates = trailIdentityMatcher.matchingTrails(
                from: candidates,
                identities: identities
            )
        }

        // Filter by activity configuration and proximity, return closest
        return candidates
            .filter { $0.matches(configuration) }
            .filter { $0.isNear(coordinate) }
            .min { $0.distanceFromPoint(coordinate) < $1.distanceFromPoint(coordinate) }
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
    ///   - renderedIdentities: Rendered identity candidates at tap location.
    /// - Returns: The closest matching trail within tap threshold, or nil if none found.
    private func findTrailAtCoordinateAsync(
        _ coordinate: CLLocationCoordinate2D,
        configuration: MapLayerConfiguration,
        renderedIdentities: Set<TrailFeatureIdentity>?
    ) async -> CachedTrail? {
        guard let regionId = await findRegionWithTrails(at: coordinate) else { return nil }

        // Load trails off main thread
        let trails: [CachedTrail]? = await Task.detached { [trailRepository] in
            try? trailRepository.loadTrails(for: regionId)
        }.value

        guard let trails else { return nil }

        return resolveTrail(
            from: trails,
            at: coordinate,
            configuration: configuration,
            renderedIdentities: renderedIdentities
        )
    }
}

/// Shared helper logic for `MLNMapView` coordinators used by map representables.
enum MapCoordinatorSupport {
    /// Returns whether style reload is required based on style/configuration changes.
    ///
    /// - Parameters:
    ///   - currentStyle: Coordinator's currently applied style.
    ///   - currentLayerConfiguration: Coordinator's currently applied layer configuration.
    ///   - styleManager: Style manager with latest desired values.
    /// - Returns: `true` when style or layer configuration changed.
    static func shouldReloadStyle(
        currentStyle: MapStyle,
        currentLayerConfiguration: MapLayerConfiguration,
        styleManager: MapStyleManager
    ) -> Bool {
        currentStyle != styleManager.currentStyle ||
            currentLayerConfiguration != styleManager.layerConfiguration
    }

    /// Reloads map style when completed-region count increases.
    ///
    /// - Parameters:
    ///   - tracker: Mutable tracker storing previous completed-region count.
    ///   - mapView: Map view whose style may be reloaded.
    ///   - newCompletedRegionsCount: Latest completed-region count.
    /// - Returns: `true` when reload was triggered.
    static func reloadStyleIfCompletedRegionsIncreased(
        tracker: inout CompletedRegionRefreshTracker,
        on mapView: MLNMapView,
        newCompletedRegionsCount: Int
    ) -> Bool {
        guard tracker.shouldReloadStyle(for: newCompletedRegionsCount) else {
            return false
        }

        mapView.reloadStyle(nil)
        return true
    }

    /// Applies shared post-load style configuration hooks.
    ///
    /// - Parameters:
    ///   - style: Loaded style instance.
    ///   - configuration: Current layer configuration.
    ///   - contourProvider: Contour source provider for runtime overlays.
    static func applyPostLoadStyleConfiguration(
        to style: MLNStyle,
        configuration: MapLayerConfiguration,
        contourProvider: ContourTileProviding = ThunderforestContourProvider()
    ) {
        MapLayerConfigurator.applyPostLoadModifications(
            to: style,
            configuration: configuration,
            contourProvider: contourProvider
        )
        MapLayerConfigurator.verifyContourLayers(in: style)
    }
}

/// Tracks completed-region counts and determines whether style refresh is needed.
///
/// Shared between map coordinators so style-reload policy remains consistent.
struct CompletedRegionRefreshTracker {
    /// Last observed number of completed regions.
    var completedRegionsCount: Int = 0

    /// Updates internal count and reports whether style should be reloaded.
    ///
    /// - Parameter newCompletedRegionsCount: Newly observed completed region count.
    /// - Returns: `true` when count increased and style should reload.
    mutating func shouldReloadStyle(for newCompletedRegionsCount: Int) -> Bool {
        let previousCount = completedRegionsCount
        completedRegionsCount = newCompletedRegionsCount
        return newCompletedRegionsCount > previousCount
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
