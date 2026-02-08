import MapLibre
@testable import MapOutClone
import SwiftUI
import Testing

@Suite("MapView Tests")
struct MapViewTests {
    @Test("MapView can be instantiated with style manager")
    func mapViewCanBeInstantiatedWithStyleManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(
            styleManager: styleManager
        )
        #expect(mapView != nil)
    }

    @Test("MapView conforms to UIViewRepresentable")
    func mapViewConformsToUIViewRepresentable() {
        let styleManager = MapStyleManager()
        let _: any UIViewRepresentable = MapView(
            styleManager: styleManager
        )
    }

    @Test("MapView creates coordinator with style manager")
    func mapViewCreatesCoordinatorWithStyleManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(
            styleManager: styleManager
        )
        let coordinator = mapView.makeCoordinator()
        #expect(coordinator.currentStyle == styleManager.currentStyle)
    }
}

@Suite("MapView Coordinator Tests")
struct MapViewCoordinatorTests {
    @Test("Coordinator initializes with current style from manager")
    func coordinatorInitializesWithCurrentStyle() {
        let styleManager = MapStyleManager()
        styleManager.setStyle(.standard)
        let mapView = MapView(
            styleManager: styleManager
        )
        let coordinator = mapView.makeCoordinator()
        #expect(coordinator.currentStyle == .standard)
    }

    @Test("Coordinator tracks style changes")
    func coordinatorTracksStyleChanges() {
        let styleManager = MapStyleManager()
        let mapView = MapView(
            styleManager: styleManager
        )
        let coordinator = mapView.makeCoordinator()
        // Initially standard (default)
        #expect(coordinator.currentStyle == .standard)
        // Simulate style change
        coordinator.currentStyle = .terrain
        #expect(coordinator.currentStyle == .terrain)
    }

    @Test("Coordinator accepts offline manager")
    func coordinatorAcceptsOfflineManager() {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager(styleManager: MapStyleManager())
        let mapView = MapView(
            styleManager: styleManager,
            offlineManager: offlineManager
        )
        let coordinator = mapView.makeCoordinator()
        #expect(coordinator.offlineManager != nil)
    }

    @Test("Coordinator works without offline manager")
    func coordinatorWorksWithoutOfflineManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(
            styleManager: styleManager
        )
        let coordinator = mapView.makeCoordinator()
        #expect(coordinator.offlineManager == nil)
    }

    @Test("Coordinator post-load configuration follows current layer configuration")
    func coordinatorPostLoadConfigurationFollowsCurrentLayerConfiguration() {
        let styleManager = MapStyleManager()
        var configuration = MapLayerConfiguration()
        configuration.contoursEnabled = false
        styleManager.layerConfiguration = configuration

        let mapView = MapView(
            styleManager: styleManager
        )
        let coordinator = mapView.makeCoordinator()

        #expect(coordinator.postLoadLayerConfiguration() == configuration)

        var updatedConfiguration = configuration
        updatedConfiguration.hillshadeEnabled = false
        coordinator.currentLayerConfiguration = updatedConfiguration

        #expect(coordinator.postLoadLayerConfiguration() == updatedConfiguration)
    }

    @Test("Coordinator reloads style when completed region count increases")
    func coordinatorReloadsStyleWhenCompletedRegionCountIncreases() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let trackingMapView = ReloadTrackingMapView(frame: .zero)

        coordinator.completedRegionsCount = 0
        coordinator.refreshMapIfCompletedRegionsIncreased(
            on: trackingMapView,
            newCompletedRegionsCount: 1
        )

        #expect(trackingMapView.reloadCount == 1)
        #expect(coordinator.completedRegionsCount == 1)
    }

    @Test("Coordinator does not reload style when completed region count is unchanged")
    func coordinatorDoesNotReloadStyleWhenCompletedRegionCountIsUnchanged() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let trackingMapView = ReloadTrackingMapView(frame: .zero)

        coordinator.completedRegionsCount = 1
        coordinator.refreshMapIfCompletedRegionsIncreased(
            on: trackingMapView,
            newCompletedRegionsCount: 1
        )

        #expect(trackingMapView.reloadCount == 0)
        #expect(coordinator.completedRegionsCount == 1)
    }

    @Test("Coordinator does not reload style when completed region count decreases")
    func coordinatorDoesNotReloadStyleWhenCompletedRegionCountDecreases() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let trackingMapView = ReloadTrackingMapView(frame: .zero)

        coordinator.completedRegionsCount = 2
        coordinator.refreshMapIfCompletedRegionsIncreased(
            on: trackingMapView,
            newCompletedRegionsCount: 1
        )

        #expect(trackingMapView.reloadCount == 0)
        #expect(coordinator.completedRegionsCount == 1)
    }

    @Test("Trail tap detection is disabled below trail display zoom")
    func trailTapDetectionDisabledBelowDisplayZoom() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        #expect(
            !coordinator.shouldDetectTrailTap(
                atZoom: MapConfig.trailDisplayMinZoom - 0.1,
                configuration: config
            )
        )
        #expect(
            coordinator.shouldDetectTrailTap(
                atZoom: MapConfig.trailDisplayMinZoom,
                configuration: config
            )
        )
    }

    @Test("Trail tap detection is disabled when all trail layers are off")
    func trailTapDetectionDisabledWhenTrailsHidden() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        #expect(!coordinator.shouldDetectTrailTap(atZoom: 15.0, configuration: config))
    }

    /// Verifies no identities are produced when no rendered trail features exist at tap time.
    ///
    /// NOTE: Production code now uses proximity-only matching (OpenMapTiles lacks osm_id).
    /// These identity-based tests validate the extraction logic for future tile providers.
    @Test("Trail tap yields no identities when no rendered features at tap point")
    func trailTapYieldsNoIdentitiesWhenNoRenderedFeaturesAtTapPoint() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, _, _ in [] }

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 100, y: 100),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 15,
            configuration: config
        )

        #expect(identities.isEmpty)
    }

    /// Verifies policy blocks trail interactivity even when rendered features exist.
    ///
    /// NOTE: Production code now uses proximity-only matching (OpenMapTiles lacks osm_id).
    /// These identity-based tests validate the extraction logic for future tile providers.
    @Test("Rendered trail features do not pass when trail toggles are disabled")
    func renderedTrailFeaturesDoNotPassWhenTrailTogglesAreDisabled() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, _, _ in
            [RenderedFeatureAttributes(values: ["osm_id": "77", "osm_type": "way"])]
        }

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = false
        config.cyclingTrailsEnabled = false
        config.horseTrailsEnabled = false
        config.skiTrailsEnabled = false

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 100, y: 100),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 15,
            configuration: config
        )

        #expect(identities.isEmpty)
    }

    /// Verifies rendered features produce identity candidates when policy allows taps.
    ///
    /// NOTE: Production code now uses proximity-only matching (OpenMapTiles lacks osm_id).
    /// These identity-based tests validate the extraction logic for future tile providers.
    @Test("Rendered trail feature produces identity when policy allows")
    func renderedTrailFeatureProducesIdentityWhenPolicyAllows() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, _, _ in
            [RenderedFeatureAttributes(values: ["osm_id": "101", "osm_type": "relation"])]
        }

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 100, y: 100),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 15,
            configuration: config
        )

        #expect(identities == [TrailFeatureIdentity(id: 101, featureType: .relation)])
    }

    /// Verifies missing identity attributes fail closed.
    ///
    /// NOTE: Production code now uses proximity-only matching (OpenMapTiles lacks osm_id).
    /// These identity-based tests validate the extraction logic for future tile providers.
    @Test("Rendered feature without identity keys produces no selection candidates")
    func renderedFeatureWithoutIdentityKeysProducesNoSelectionCandidates() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, _, _ in
            [RenderedFeatureAttributes(values: ["name": "Unnamed path"])]
        }

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 100, y: 100),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 15,
            configuration: config
        )

        #expect(identities.isEmpty)
    }

    /// Verifies tap-gating remains tied to tap location, not global rendered state.
    @Test("Rendered feature outside tap-hit area does not pass tap gate")
    func renderedFeatureOutsideTapHitAreaDoesNotPassTapGate() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, point, _ in
            let syntheticRenderedArea = CGRect(x: 90, y: 90, width: 20, height: 20)
            guard syntheticRenderedArea.contains(point) else { return [] }
            return [RenderedFeatureAttributes(values: ["osm_id": "88", "osm_type": "way"])]
        }

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 240, y: 240),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 15,
            configuration: config
        )

        #expect(identities.isEmpty)
    }

    /// Verifies non-matching rendered identity candidates fail closed.
    @Test("Trail resolution fails closed when rendered identity does not match cached trails")
    func trailResolutionFailsClosedWhenRenderedIdentityDoesNotMatchCachedTrails() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let coordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
        let trails = [makeTrail(id: 1001, isRelation: false, coordinate: coordinate)]

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        let renderedIdentities: Set<TrailFeatureIdentity> = [
            TrailFeatureIdentity(id: 9999, featureType: .way),
        ]

        let resolved = coordinator.resolveTrail(
            from: trails,
            at: coordinate,
            configuration: config,
            renderedIdentities: renderedIdentities
        )

        #expect(resolved == nil)
    }

    /// Verifies nearest matching trail is selected from identity-constrained candidates.
    @Test("Trail resolution returns closest matching trail when policy and identity pass")
    func trailResolutionReturnsClosestMatchingTrailWhenPolicyAndIdentityPass() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let tapCoordinate = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)
        let nearTrail = makeTrail(id: 1234, isRelation: false, coordinate: tapCoordinate)
        let farTrail = makeTrail(
            id: 1234,
            isRelation: false,
            coordinate: CLLocationCoordinate2D(latitude: 46.85, longitude: 8.25)
        )

        var config = MapLayerConfiguration()
        config.hikingTrailsEnabled = true
        let renderedIdentities: Set<TrailFeatureIdentity> = [
            TrailFeatureIdentity(id: 1234, featureType: .way),
        ]

        let resolved = coordinator.resolveTrail(
            from: [farTrail, nearTrail],
            at: tapCoordinate,
            configuration: config,
            renderedIdentities: renderedIdentities
        )

        #expect(resolved == nearTrail)
    }

    /// Creates a deterministic cached trail for tap-resolution tests.
    ///
    /// - Parameters:
    ///   - id: OSM element id.
    ///   - isRelation: Whether the element is a relation.
    ///   - coordinate: Coordinate used for both geometry and bounds.
    /// - Returns: Minimal cached trail.
    private func makeTrail(
        id: Int64,
        isRelation: Bool,
        coordinate: CLLocationCoordinate2D
    ) -> CachedTrail {
        CachedTrail(
            id: id,
            isRelation: isRelation,
            name: nil,
            geometry: [Coordinate(lat: coordinate.latitude, lon: coordinate.longitude)],
            bounds: CoordinateBounds(
                southwest: coordinate,
                northeast: coordinate
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )
    }
}

@Suite("MapView Coordinator Policy Tests")
struct MapViewCoordinatorPolicyTests {
    /// Verifies map-grid taps are blocked when policy marks map-grid non-interactable.
    @Test("Map grid tap is ignored when map-grid policy is non-interactable")
    func mapGridTapIgnoredWhenMapGridPolicyIsNonInteractable() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let mapLibreView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 300, height: 300), styleURL: nil)
        mapLibreView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 10, animated: false)

        let cell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            zoom: GridCell.displayGridZoom(forMapZoom: 10)
        )

        #expect(!coordinator.shouldHandleMapGridTap(cell, on: mapLibreView))
    }

    /// Verifies map-grid render gate requires the tapped cell itself to be visible/tappable.
    @Test("Map grid tap is ignored when tapped cell is not a visible candidate")
    func mapGridTapIgnoredWhenTappedCellIsNotVisibleCandidate() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        let mapLibreView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 300, height: 300), styleURL: nil)
        mapLibreView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 12, animated: false)

        let farAwayCell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 40.0, longitude: -74.0),
            zoom: GridCell.displayGridZoom(forMapZoom: 12)
        )

        #expect(!coordinator.shouldHandleMapGridTap(farAwayCell, on: mapLibreView))
    }

    /// Verifies map-grid taps fail when policy allows but render gate has no tap candidates.
    @Test("Map grid tap is ignored when render gate returns no visible candidates")
    func mapGridTapIgnoredWhenRenderGateReturnsNoVisibleCandidates() {
        let styleManager = MapStyleManager()
        let policy = FixedInteractivityPolicy(
            decisions: [
                .mapGrid: InteractivityDecision(isInteractable: true, renderGate: .visibleGridCells),
            ]
        )
        let mapView = MapView(styleManager: styleManager, interactivityPolicy: policy)
        let coordinator = mapView.makeCoordinator()
        coordinator.visibleGridCellsProvider = { _, _, _, _ in [] }

        let mapLibreView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 300, height: 300), styleURL: nil)
        mapLibreView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 12, animated: false)
        let cell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            zoom: GridCell.displayGridZoom(forMapZoom: 12)
        )

        #expect(!coordinator.shouldHandleMapGridTap(cell, on: mapLibreView))
    }

    /// Verifies map-grid taps fail when render candidates exist but do not match tapped cell.
    @Test("Map grid tap is ignored when visible candidates do not include tapped cell")
    func mapGridTapIgnoredWhenVisibleCandidatesDoNotIncludeTappedCell() {
        let styleManager = MapStyleManager()
        let policy = FixedInteractivityPolicy(
            decisions: [
                .mapGrid: InteractivityDecision(isInteractable: true, renderGate: .visibleGridCells),
            ]
        )
        let mapView = MapView(styleManager: styleManager, interactivityPolicy: policy)
        let coordinator = mapView.makeCoordinator()

        let mapLibreView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 300, height: 300), styleURL: nil)
        mapLibreView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 12, animated: false)

        let tappedCell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            zoom: GridCell.displayGridZoom(forMapZoom: 12)
        )
        let otherCell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 46.9, longitude: 8.3),
            zoom: GridCell.displayGridZoom(forMapZoom: 12)
        )
        coordinator.visibleGridCellsProvider = { _, _, _, _ in
            [
                InteractiveGridOverlayView.GridCellRenderData(
                    cell: otherCell,
                    screenCorners: [
                        CGPoint(x: 0, y: 0),
                        CGPoint(x: 10, y: 0),
                        CGPoint(x: 10, y: 10),
                        CGPoint(x: 0, y: 10),
                    ],
                    isDownloaded: false
                ),
            ]
        }

        #expect(!coordinator.shouldHandleMapGridTap(tappedCell, on: mapLibreView))
    }

    /// Verifies map-grid tap behavior is driven by policy decision only.
    @Test("Map grid tap remains blocked when policy denies despite visible matching cell")
    func mapGridTapRemainsBlockedWhenPolicyDeniesDespiteVisibleMatchingCell() {
        let styleManager = MapStyleManager()
        let policy = FixedInteractivityPolicy(
            decisions: [
                .mapGrid: InteractivityDecision(isInteractable: false, renderGate: .visibleGridCells),
            ]
        )
        let mapView = MapView(styleManager: styleManager, interactivityPolicy: policy)
        let coordinator = mapView.makeCoordinator()

        let mapLibreView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 300, height: 300), styleURL: nil)
        mapLibreView.setCenter(CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2), zoomLevel: 7, animated: false)

        let tappedCell = GridCell.from(
            coordinate: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            zoom: GridCell.displayGridZoom(forMapZoom: 7)
        )
        coordinator.visibleGridCellsProvider = { _, _, _, _ in
            [
                InteractiveGridOverlayView.GridCellRenderData(
                    cell: tappedCell,
                    screenCorners: [
                        CGPoint(x: 0, y: 0),
                        CGPoint(x: 10, y: 0),
                        CGPoint(x: 10, y: 10),
                        CGPoint(x: 0, y: 10),
                    ],
                    isDownloaded: false
                ),
            ]
        }

        #expect(!coordinator.shouldHandleMapGridTap(tappedCell, on: mapLibreView))
    }

    /// Verifies trail tap behavior follows policy output, not duplicated local zoom/toggle checks.
    @Test("Rendered trail identities are produced when policy allows even if local toggles and zoom are restrictive")
    func renderedTrailIdentitiesAreProducedWhenPolicyAllowsEvenIfLocalInputsAreRestrictive() {
        let styleManager = MapStyleManager()
        let policy = FixedInteractivityPolicy(
            decisions: [
                .trails: InteractivityDecision(
                    isInteractable: true,
                    renderGate: .visibleFeatures(layerIDs: [.trails])
                ),
            ]
        )
        let mapView = MapView(styleManager: styleManager, interactivityPolicy: policy)
        let coordinator = mapView.makeCoordinator()
        coordinator.renderedFeatureAttributesProvider = { _, _, _ in
            [RenderedFeatureAttributes(values: ["osm_id": "321", "osm_type": "way"])]
        }

        var restrictiveConfiguration = MapLayerConfiguration()
        restrictiveConfiguration.hikingTrailsEnabled = false
        restrictiveConfiguration.cyclingTrailsEnabled = false
        restrictiveConfiguration.horseTrailsEnabled = false
        restrictiveConfiguration.skiTrailsEnabled = false

        let identities = coordinator.renderedTrailIdentities(
            at: CGPoint(x: 100, y: 100),
            on: MLNMapView(frame: .zero, styleURL: nil),
            zoom: 1,
            configuration: restrictiveConfiguration
        )

        #expect(identities == [TrailFeatureIdentity(id: 321, featureType: .way)])
    }
}

/// Tracks how often map style reload is requested.
private final class ReloadTrackingMapView: MLNMapView {
    /// Number of times `reloadStyle(_:)` was called.
    private(set) var reloadCount = 0

    /// Creates a tracking map view with a nil style URL.
    ///
    /// - Parameter frame: Initial frame.
    override init(frame: CGRect) {
        super.init(frame: frame, styleURL: nil)
    }

    /// Unavailable storyboard initializer.
    ///
    /// - Parameter coder: Decoder.
    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Records style reload requests.
    ///
    /// - Parameter sender: Optional sender for the IBAction signature.
    override func reloadStyle(_: Any?) {
        reloadCount += 1
    }
}

@Suite("MapConfig Zoom Configuration Tests")
struct MapConfigZoomConfigurationTests {
    @Test("Max map zoom level is 17 (overzoom enabled)")
    func maxMapZoomLevelIsSeventeen() {
        // With overzoom, online and offline limits are the same
        #expect(MapConfig.maxMapZoom == 17)
    }

    @Test("Max offline download zoom level is 17")
    func maxOfflineDownloadZoomLevelIsSeventeen() {
        #expect(MapConfig.maxOfflineDownloadZoom == 17)
    }

    @Test("Grayscale threshold is at zoom 10")
    func grayscaleThresholdIsTen() {
        // Grayscale overlay activates at zoom 10 to indicate non-downloaded areas
        #expect(MapConfig.grayscaleThreshold == 10)
    }

    @Test("Offline zoom level allows street-level detail")
    func offlineZoomAllowsStreetLevel() {
        // Zoom level 17+ provides street-level detail
        #expect(MapConfig.maxOfflineDownloadZoom >= 17)
    }
}

@Suite("Contour Configuration Tests")
struct ContourConfigurationTests {
    @Test("Thunderforest API key is configured")
    func thunderforestAPIKeyIsConfigured() {
        let apiKey = Secrets.thunderforestAPIKey
        #expect(!apiKey.isEmpty)
        #expect(apiKey != "YOUR_API_KEY")
    }

    @Test("Thunderforest API key has expected format")
    func thunderforestAPIKeyHasExpectedFormat() {
        let apiKey = Secrets.thunderforestAPIKey
        // Thunderforest API keys are 32-character hex strings
        #expect(apiKey.count == 32)
        let isAllHex = apiKey.allSatisfy(\.isHexDigit)
        #expect(isAllHex)
    }
}

/// Fixed policy test double for deterministic coordinator behavior tests.
private struct FixedInteractivityPolicy: InteractivityPolicyProviding {
    /// Predefined decisions keyed by interaction target.
    let decisions: [InteractionTarget: InteractivityDecision]

    /// Returns the predefined decision for the target or fail-closed fallback.
    ///
    /// - Parameters:
    ///   - target: Target being evaluated.
    ///   - state: Current canonical interactivity state.
    /// - Returns: Predefined decision when available.
    func decision(for target: InteractionTarget, state _: InteractivityState) -> InteractivityDecision {
        decisions[target] ?? InteractivityDecision(isInteractable: false, renderGate: .none)
    }
}
