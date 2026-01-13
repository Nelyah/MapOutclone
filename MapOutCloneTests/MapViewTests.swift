import MapLibre
import SwiftUI
import Testing

@testable import MapOutClone

@Suite("MapView Tests")
struct MapViewTests {
    @Test("MapView can be instantiated with style manager")
    func mapViewCanBeInstantiatedWithStyleManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        #expect(mapView != nil)
    }

    @Test("MapView conforms to UIViewRepresentable")
    func mapViewConformsToUIViewRepresentable() {
        let styleManager = MapStyleManager()
        let _: any UIViewRepresentable = MapView(styleManager: styleManager)
    }

    @Test("MapView creates coordinator with style manager")
    func mapViewCreatesCoordinatorWithStyleManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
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
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()
        #expect(coordinator.currentStyle == .standard)
    }

    @Test("Coordinator tracks style changes")
    func coordinatorTracksStyleChanges() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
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
        let offlineManager = OfflineManager()
        let mapView = MapView(styleManager: styleManager, offlineManager: offlineManager)
        let coordinator = mapView.makeCoordinator()

        #expect(coordinator.offlineManager != nil)
    }

    @Test("Coordinator works without offline manager")
    func coordinatorWorksWithoutOfflineManager() {
        let styleManager = MapStyleManager()
        let mapView = MapView(styleManager: styleManager)
        let coordinator = mapView.makeCoordinator()

        #expect(coordinator.offlineManager == nil)
    }

    @Test("Coordinator accepts zoom limit callback")
    func coordinatorAcceptsZoomLimitCallback() {
        var callbackInvoked = false
        let styleManager = MapStyleManager()
        let mapView = MapView(
            styleManager: styleManager,
            onZoomLimitReached: { _ in callbackInvoked = true }
        )
        let coordinator = mapView.makeCoordinator()

        // Callback should not be invoked until actual zoom limit is reached
        #expect(!callbackInvoked)
        #expect(coordinator.onZoomLimitReached != nil)
    }
}

@Suite("MapView Zoom Configuration Tests")
struct MapViewZoomConfigurationTests {
    @Test("Max online zoom level is 10")
    func maxOnlineZoomLevelIsTen() {
        #expect(MapView.maxOnlineZoomLevel == 10)
    }

    @Test("Max offline zoom level is 17")
    func maxOfflineZoomLevelIsSeventeen() {
        #expect(MapView.maxOfflineZoomLevel == 17)
    }

    @Test("Offline zoom level is greater than online zoom level")
    func offlineZoomGreaterThanOnline() {
        #expect(MapView.maxOfflineZoomLevel > MapView.maxOnlineZoomLevel)
    }

    @Test("Online zoom level allows regional view")
    func onlineZoomAllowsRegionalView() {
        // At zoom 10, one tile covers approximately 50km at mid-latitudes
        // This ensures users can browse the map without hitting rate limits
        #expect(MapView.maxOnlineZoomLevel <= 10)
    }

    @Test("Offline zoom level allows street-level detail")
    func offlineZoomAllowsStreetLevel() {
        // Zoom level 17+ provides street-level detail
        #expect(MapView.maxOfflineZoomLevel >= 17)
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
        #expect(apiKey.allSatisfy(\.isHexDigit))
    }
}
