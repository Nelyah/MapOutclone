import CoreLocation
import MapLibre
import Testing

@testable import MapOutClone

/// Behavior tests for `GridSelectionMapView` coordinator state updates.
@Suite("GridSelectionMapView Behavior Tests")
struct GridSelectionMapViewBehaviorTests {
    /// Verifies style reload is triggered when completed region count increases.
    @Test("Coordinator reloads style when completed region count increases")
    func coordinatorReloadsStyleWhenCompletedRegionCountIncreases() {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager(styleManager: styleManager)
        let selectionManager = GridSelectionManager(offlineManager: offlineManager)
        let mapView = GridSelectionMapView(
            styleManager: styleManager,
            selectionManager: selectionManager,
            offlineManager: offlineManager
        )
        let coordinator = mapView.makeCoordinator()
        let trackingMapView = ReloadTrackingGridSelectionMapView(frame: .zero)

        coordinator.completedRegionsCount = 0
        coordinator.refreshMapIfCompletedRegionsIncreased(
            on: trackingMapView,
            newCompletedRegionsCount: 1
        )

        #expect(trackingMapView.reloadCount == 1)
        #expect(coordinator.completedRegionsCount == 1)
    }

    /// Verifies style reload is skipped when completed region count is unchanged.
    @Test("Coordinator does not reload style when completed region count is unchanged")
    func coordinatorDoesNotReloadStyleWhenCompletedRegionCountIsUnchanged() {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager(styleManager: styleManager)
        let selectionManager = GridSelectionManager(offlineManager: offlineManager)
        let mapView = GridSelectionMapView(
            styleManager: styleManager,
            selectionManager: selectionManager,
            offlineManager: offlineManager
        )
        let coordinator = mapView.makeCoordinator()
        let trackingMapView = ReloadTrackingGridSelectionMapView(frame: .zero)

        coordinator.completedRegionsCount = 1
        coordinator.refreshMapIfCompletedRegionsIncreased(
            on: trackingMapView,
            newCompletedRegionsCount: 1
        )

        #expect(trackingMapView.reloadCount == 0)
        #expect(coordinator.completedRegionsCount == 1)
    }

    /// Verifies grid selection map applies programmatic hillshade overlay after style load.
    @Test("Grid selection map applies hillshade overlay after style load")
    @MainActor
    func gridSelectionMapAppliesHillshadeOverlayAfterStyleLoad() async throws {
        let styleManager = MapStyleManager()
        var layerConfiguration = styleManager.layerConfiguration
        layerConfiguration.hillshadeEnabled = true
        styleManager.layerConfiguration = layerConfiguration
        await styleManager.prepareInitialStyle()

        let offlineManager = OfflineManager(styleManager: styleManager)
        let selectionManager = GridSelectionManager(offlineManager: offlineManager)
        let selectionMapView = GridSelectionMapView(
            styleManager: styleManager,
            selectionManager: selectionManager,
            offlineManager: offlineManager,
            initialCenter: CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2),
            initialZoom: 10
        )
        let coordinator = selectionMapView.makeCoordinator()

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Expected currentRenderStyleURL to be available")
            return
        }

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 400), styleURL: styleURL)
        mapView.delegate = coordinator

        try await waitForStyleToLoad(on: mapView, timeoutSeconds: 15)

        guard let style = mapView.style else {
            Issue.record("Expected style to load")
            return
        }

        coordinator.mapView(mapView, didFinishLoading: style)
        let hillshadeLayer = style.layer(withIdentifier: LayerID.hillshade.identifier)

        #expect(hillshadeLayer != nil)
    }

    /// Verifies selection-grid taps are blocked when selection mode is not active.
    @Test("Selection grid tap is ignored when not in selection mode")
    func selectionGridTapIgnoredWhenNotInSelectionMode() {
        let setup = makeTapGateSetup(isInSelectionMode: false)
        let isHandled = setup.coordinator.shouldHandleSelectionGridTap(
            setup.cell,
            mapZoom: setup.mapView.zoomLevel
        )

        #expect(!isHandled)
    }

    /// Verifies selection-grid taps are accepted when selection mode is active and tapped cell is visible.
    @Test("Selection grid tap works when selection mode is active and tapped cell is visible")
    func selectionGridTapWorksWhenSelectionModeIsActiveAndTappedCellIsVisible() {
        let setup = makeTapGateSetup(isInSelectionMode: true)
        let isHandled = setup.coordinator.shouldHandleSelectionGridTap(
            setup.cell,
            mapZoom: setup.mapView.zoomLevel
        )

        #expect(isHandled)
    }

    /// Verifies tap gating is derived from current map state, not stale cached render data.
    @Test("Selection grid tap is blocked when map moved and tapped cell is no longer visible")
    func selectionGridTapBlockedWhenMapMovedAndTappedCellNoLongerVisible() {
        let setup = makeTapGateSetup(isInSelectionMode: true)
        let originalCell = setup.cell

        // Move camera far from original cell without forcing overlay recomputation.
        setup.mapView.setCenter(
            CLLocationCoordinate2D(latitude: 0, longitude: 0),
            zoomLevel: MapConfig.grayscaleThreshold,
            animated: false
        )

        let isHandled = setup.coordinator.shouldHandleSelectionGridTap(
            originalCell,
            mapZoom: setup.mapView.zoomLevel
        )

        #expect(!isHandled)
    }

    /// Verifies selection-grid tap acceptance is determined by policy output only.
    @Test("Selection grid tap acceptance follows policy decision")
    func selectionGridTapAcceptanceFollowsPolicyDecision() {
        let allowPolicy = FixedSelectionInteractivityPolicy(
            decision: InteractivityDecision(isInteractable: true, renderGate: .visibleGridCells)
        )
        let denyPolicy = FixedSelectionInteractivityPolicy(
            decision: InteractivityDecision(isInteractable: false, renderGate: .visibleGridCells)
        )

        let allowedSetup = makeTapGateSetup(
            isInSelectionMode: false,
            interactivityPolicy: allowPolicy
        )
        let deniedSetup = makeTapGateSetup(
            isInSelectionMode: true,
            interactivityPolicy: denyPolicy
        )

        let isAllowed = allowedSetup.coordinator.shouldHandleSelectionGridTap(
            allowedSetup.cell,
            mapZoom: allowedSetup.mapView.zoomLevel
        )
        let isDenied = deniedSetup.coordinator.shouldHandleSelectionGridTap(
            deniedSetup.cell,
            mapZoom: deniedSetup.mapView.zoomLevel
        )

        #expect(isAllowed)
        #expect(!isDenied)
    }

    /// Waits until style is loaded or timeout is reached.
    ///
    /// - Parameters:
    ///   - mapView: Map view whose style should load.
    ///   - timeoutSeconds: Maximum wait duration in seconds.
    @MainActor
    private func waitForStyleToLoad(
        on mapView: MLNMapView,
        timeoutSeconds: TimeInterval
    ) async throws {
        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < timeoutSeconds {
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Creates deterministic coordinator/map/cell setup for selection-grid tap-gating tests.
    ///
    /// - Parameters:
    ///   - isInSelectionMode: Whether selection mode should be active in state passed to policy.
    ///   - interactivityPolicy: Policy implementation used by the coordinator.
    /// - Returns: Deterministic setup bundle containing coordinator, map view, and center cell.
    private func makeTapGateSetup(
        isInSelectionMode: Bool,
        interactivityPolicy: any InteractivityPolicyProviding = InteractivityPolicyEngine()
    ) -> TapGateSetup {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager(styleManager: styleManager)
        let selectionManager = GridSelectionManager(offlineManager: offlineManager)
        let center = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)

        let selectionMapView = GridSelectionMapView(
            styleManager: styleManager,
            selectionManager: selectionManager,
            offlineManager: offlineManager,
            interactivityPolicy: interactivityPolicy,
            isInSelectionMode: isInSelectionMode,
            initialCenter: center,
            initialZoom: MapConfig.grayscaleThreshold
        )
        let coordinator = selectionMapView.makeCoordinator()
        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 400), styleURL: nil)
        mapView.setCenter(center, zoomLevel: MapConfig.grayscaleThreshold, animated: false)
        coordinator.setupGridOverlay(on: mapView)
        coordinator.updateGridOverlay(on: mapView)

        let cell = GridCell.from(
            coordinate: center,
            zoom: Int(MapConfig.grayscaleThreshold)
        )
        return TapGateSetup(
            coordinator: coordinator,
            mapView: mapView,
            cell: cell
        )
    }
}

/// Deterministic setup bundle for selection-grid tap-gating tests.
private struct TapGateSetup {
    /// Coordinator under test.
    let coordinator: GridSelectionMapView.Coordinator

    /// Map view used for coordinate/visibility evaluation.
    let mapView: MLNMapView

    /// Tap target cell anchored at setup center.
    let cell: GridCell
}

/// Tracks reload requests in coordinator tests.
private final class ReloadTrackingGridSelectionMapView: MLNMapView {
    /// Number of times `reloadStyle(_:)` was called.
    private(set) var reloadCount = 0

    /// Creates a tracking map view with a nil style URL.
    ///
    /// - Parameter frame: Initial view frame.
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
    /// - Parameter sender: Optional sender for IBAction compatibility.
    override func reloadStyle(_: Any?) {
        reloadCount += 1
    }
}

/// Fixed-policy test double for selection-grid tap-gating tests.
private struct FixedSelectionInteractivityPolicy: InteractivityPolicyProviding {
    /// Decision returned for all targets.
    let decision: InteractivityDecision

    /// Returns predefined decision for the requested target.
    ///
    /// - Parameters:
    ///   - target: Interaction target under evaluation.
    ///   - state: Canonical interactivity state.
    /// - Returns: Preconfigured deterministic decision.
    func decision(for _: InteractionTarget, state _: InteractivityState) -> InteractivityDecision {
        decision
    }
}
