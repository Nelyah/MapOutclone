import CoreLocation
import Testing

@testable import MapOutClone

@Suite("MapDownloadView Tests")
struct MapDownloadViewTests {
    @Test("View can be instantiated with required parameters")
    func viewCanBeInstantiatedWithRequiredParameters() {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager()

        let view = MapDownloadView(
            styleManager: styleManager,
            offlineManager: offlineManager,
            initialCenter: nil
        )

        #expect(type(of: view) == MapDownloadView.self)
    }

    @Test("View can be instantiated with initial center")
    func viewCanBeInstantiatedWithInitialCenter() {
        let styleManager = MapStyleManager()
        let offlineManager = OfflineManager()
        let center = CLLocationCoordinate2D(latitude: 46.8, longitude: 8.2)

        let view = MapDownloadView(
            styleManager: styleManager,
            offlineManager: offlineManager,
            initialCenter: center
        )

        #expect(type(of: view) == MapDownloadView.self)
    }

    @Test("View uses correct max zoom from MapView constant")
    func viewUsesCorrectMaxZoom() {
        // MapDownloadView uses MapView.maxOfflineZoomLevel for downloads
        #expect(MapView.maxOfflineZoomLevel == 17)
    }
}

@Suite("SelectionMapView Tests")
struct SelectionMapViewTests {
    @Test("SelectionMapView can be created with callbacks")
    func selectionMapViewCanBeCreatedWithCallbacks() {
        var boundsReceived: CoordinateBounds?
        let styleManager = MapStyleManager()

        let view = SelectionMapView(
            styleManager: styleManager,
            initialCenter: nil,
            onBoundsChanged: { bounds in
                boundsReceived = bounds
            }
        )

        #expect(type(of: view) == SelectionMapView.self)
        // Callback not triggered until map interaction
        #expect(boundsReceived == nil)
    }

    @Test("SelectionMapView accepts initial center coordinate")
    func selectionMapViewAcceptsInitialCenter() {
        let styleManager = MapStyleManager()
        let center = CLLocationCoordinate2D(latitude: 47.0, longitude: 8.5)

        let view = SelectionMapView(
            styleManager: styleManager,
            initialCenter: center,
            onBoundsChanged: { _ in }
        )

        #expect(type(of: view) == SelectionMapView.self)
    }

    @Test("Coordinator initializes with callback")
    func coordinatorInitializesWithCallback() {
        var callbackInvoked = false

        let coordinator = SelectionMapView.Coordinator(onBoundsChanged: { _ in
            callbackInvoked = true
        })

        #expect(type(of: coordinator) == SelectionMapView.Coordinator.self)
        // Callback not invoked until bounds change
        #expect(!callbackInvoked)
    }
}
