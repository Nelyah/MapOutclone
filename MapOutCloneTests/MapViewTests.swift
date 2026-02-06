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
